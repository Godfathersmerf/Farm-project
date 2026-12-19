## Puts the game together: world, characters, UI, input, and what "Use" does.
## Juniper's words come from the AI module (res://addons/villager_ai) when a local
## model is connected (F2), and from JuniperLines otherwise.
extends Node2D

const SCALE := 3
const OPPOSITE := {"up": "down", "down": "up", "left": "right", "right": "left"}
const MOVE_KEYS := {"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT]}
const AI_SETTINGS_PATH := "user://ai_settings.json"
const AI_MODES := {
	"off": {"label": "off", "url": "", "model": ""},
	"built-in": {"label": "built-in", "url": "", "model": ""},
	"ollama": {"label": "Ollama", "url": "http://127.0.0.1:11434", "model": "gemma4:e4b"},
	"llama-server": {"label": "llama-server", "url": "http://127.0.0.1:8080", "model": ""},
}

var world: Node2D
var entities: Node2D
var player: Walker
var juniper: Walker
var night: CanvasModulate
var hud: CanvasLayer
var lines := JuniperLines.new()
var folk: Node  # townsfolk.gd: Mira, Bram, Wren (everyone in cast.gd)
var brain: VillagerBrain
var backend: OpenAICompatBackend
var builtin: BuiltInBackend
var ai_mode := "off"
var ai_model := ""
var ai_ok := false
var camera: Camera2D
var _fade: ColorRect
var _switching := false  # true while fading between areas
var fishing_game: CanvasLayer  # fishing_minigame.gd
var monsters: Monsters
var debug: DebugTools  # debug_tools.gd: console (`) and debug room (F9); debug builds only

## Light tint over each season, multiplied with the day/night colour.
const SEASON_TINT := {"spring": Color(1, 1, 1), "summer": Color(1.0, 0.97, 0.88),
	"fall": Color(1.0, 0.9, 0.8), "winter": Color(0.9, 0.95, 1.0)}

var _path: Array[Vector2i] = []
var _path_act := Vector2i(-1, -1)
var _wander := 1.0


func _ready() -> void:
	night = CanvasModulate.new()
	add_child(night)
	world = preload("res://scripts/world.gd").new()
	world.scale = Vector2(SCALE, SCALE)
	add_child(world)
	entities = Node2D.new()
	entities.y_sort_enabled = true
	world.add_child(entities)
	world.props_parent = entities
	world.set_area("farm")
	player = Walker.new()
	player.setup(load("res://art/player/player_walk.png"), Vector2i(3, 4))
	entities.add_child(player)
	juniper = Walker.new()
	juniper.step_time = 0.26
	juniper.setup(load("res://art/npcs/juniper_walk.png"), Vector2i(15, 6))
	entities.add_child(juniper)
	var rain := CanvasLayer.new()  # rain covers the screen, wherever the camera is
	rain.scale = Vector2(SCALE, SCALE)
	rain.add_child(preload("res://scripts/weather.gd").new())
	add_child(rain)
	camera = Camera2D.new()
	camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(camera)
	camera.make_current()
	var fl := CanvasLayer.new()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fl.add_child(_fade)
	add_child(fl)
	hud = preload("res://scripts/hud.gd").new()
	add_child(hud)
	hud.slot_clicked.connect(func(i: int):
		Game.sel = i
		Game.changed.emit())
	hud.text_submitted.connect(_on_player_said)
	Game.day_ended.connect(_on_day_ended)
	monsters = Monsters.new()  # forest and mine monsters (monsters.gd)
	monsters.main = self
	add_child(monsters)
	fishing_game = preload("res://scripts/fishing_minigame.gd").new()
	add_child(fishing_game)
	fishing_game.finished.connect(_on_fish_done)
	Hooks.attach(self)  # feature systems (hooks.gd)
	if DebugTools.enabled():
		debug = DebugTools.new()
		debug.main = self
		add_child(debug)
	if TouchControls.wanted():
		var tc := TouchControls.new()
		tc.main = self
		add_child(tc)

	backend = OpenAICompatBackend.new()
	add_child(backend)
	builtin = BuiltInBackend.new()
	add_child(builtin)
	builtin.progress.connect(func(t: String, _f: float): hud.set_ai_status("AI: " + t))
	brain = VillagerBrain.new()
	brain.profile = load("res://villagers/juniper.tres")
	brain.backend = backend
	juniper.add_child(brain)
	Story.world = FarmStoryWorld.new()
	folk = preload("res://scripts/townsfolk.gd").new()
	add_child(folk)
	folk.setup(self)
	_load_ai_settings()
	_apply_ai(false)

	if Game.over:
		_end_screen()
	elif Game.day == 1 and Game.minute == 360 and not Game.npc["met"]:
		hud.toast("Welcome! Grab the hoe (1) and till the fenced field.")


func _process(delta: float) -> void:
	var on_farm: bool = world.area == "farm"
	var out := Game.npc_out()
	juniper.visible = out and on_farm  # Juniper keeps to her stall on the farm
	world.npc_tile = juniper.tile if out and on_farm else Vector2i(-99, -99)
	juniper.bubble = out and Game.npc["talked_day"] != Game.day
	world.facing_tile = player.facing_tile()
	world.show_facing = not hud.is_open() and not Game.over and not _switching and not fishing_game.active
	_update_night()
	_update_camera()
	if Game.paused or Game.over or _switching or fishing_game.active:
		return
	if not player.is_stepping() and not Areas.exit_at(world.area, player.tile).is_empty():
		_walk_through(Areas.exit_at(world.area, player.tile))
		return
	ExplorationSkill.on_frame(player, world.area)  # walk-speed perks, walking XP, foraging
	var v := _held_vec()
	if player.is_rolling():
		_path.clear()
		_path_act = Vector2i(-1, -1)
		player.roll_step(delta, world.is_blocked)
	elif v != Vector2.ZERO:
		_path.clear()
		_path_act = Vector2i(-1, -1)
		player.move_free(v, delta, world.is_blocked)
	elif not player.is_stepping():
		if not _path.is_empty():
			var n: Vector2i = _path[0]
			player.face_toward(n)
			if player.try_move(player.dir, world.is_blocked):
				_path.pop_front()
			else:
				_path.clear()
		elif _path_act.x >= 0:
			var t := _path_act
			_path_act = Vector2i(-1, -1)
			if _adjacent(player.tile, t):
				player.face_toward(t)
				act()
	_wander -= delta
	if out and on_farm and _wander <= 0.0 and not juniper.is_moving():
		_wander = randf_range(1.2, 3.4)
		var d: String = ["up", "down", "left", "right"].pick_random()
		juniper.try_move(d, func(c: Vector2i) -> bool:
			return c.x < 13 or c.x > 18 or c.y < 3 or c.y > 9 or world.is_solid(c) or player.occupies(c) or world.blockers.has(c))


# ---------- areas and camera ----------

## The camera follows the player and stops at the edges of the area. If the area is
## smaller than the screen it is centered instead. Snapped to whole art pixels.
func _update_camera() -> void:
	var view := get_viewport_rect().size
	var map: Vector2 = world.pixel_size() * SCALE
	var focus := (player.position + Vector2(8, 16)) * SCALE
	var pos := Vector2.ZERO
	for i in 2:
		if map[i] <= view[i]:
			pos[i] = (map[i] - view[i]) / 2.0
		else:
			pos[i] = clampf(focus[i] - view[i] / 2.0, 0.0, map[i] - view[i])
	camera.position = (pos / SCALE).round() * SCALE


## Fade out, move to the other area, fade in.
func _walk_through(exit: Array) -> void:
	_switching = true
	_path.clear()
	_path_act = Vector2i(-1, -1)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.18)
	await tw.finished
	go_to_area(exit[0], exit[1], exit[2])
	hud.toast(Areas.NAMES[exit[0]])
	tw = create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.22)
	await tw.finished
	_switching = false


## Put the player in an area right away (also used by tests and the morning wake-up).
func go_to_area(a: String, at: Vector2i, facing := "down") -> void:
	var new_area: bool = a != world.area
	if new_area:
		world.set_area(a)
		ExplorationSkill.on_area_entered(a)
		Game.notify("area_entered", {"area": a})
	player.place(at, facing)
	if new_area:
		monsters.area_changed(a)  # after placing the player, so nothing spawns on top of them
	folk.area_changed()
	_update_camera()


## Dodge roll (Shift or C, or the Roll button on phones): toward the held direction,
## or the way the player faces. Free, with a short cooldown.
func dodge() -> bool:
	if Game.paused or Game.over or _switching or fishing_game.active or hud.is_open():
		return false
	CombatSkill.tune_roll(player)  # combat perks: roll length and cooldown
	if not player.roll(_held_vec()):
		return false
	_path.clear()
	_path_act = Vector2i(-1, -1)
	return true


## The walking direction from the held keys (WASD / arrows, or the touch pad).
## Two keys at once walk diagonally; opposite keys cancel out.
func _held_vec() -> Vector2:
	var v := Vector2.ZERO
	for d in MOVE_KEYS:
		for k in MOVE_KEYS[d]:
			if Input.is_physical_key_pressed(k):
				v += Vector2(Walker.DIRS[d])
				break
	return v


func _adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


func _update_night() -> void:
	var a := 0.0
	if Game.minute >= 17 * 60:
		a = minf(1.0, (Game.minute - 17 * 60) / 300.0)
	if Game.rain:
		a = maxf(a, 0.3)
	night.color = SEASON_TINT[Game.season()] * Color.WHITE.lerp(Color(0.42, 0.48, 0.78), a)
	if Mine.is_cave(world.area):  # underground: always dim, darker further down
		night.color = Color(0.78, 0.74, 0.8).darkened(0.06 * Mine.floor_of(world.area))


# ---------- input ----------

func _unhandled_input(event: InputEvent) -> void:
	if debug and debug.is_open():
		return
	if Hooks.input(self, event):  # feature systems (hooks.gd)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k == KEY_F2:
			_cycle_ai()
			return
		if k == KEY_K and not fishing_game.active and not Game.over and (not hud.is_open() or hud.skills_open()):
			hud.toggle_skills()  # levels and skill trees (skills.gd, skills_screen.gd)
			return
		if k == KEY_F3 and not hud.is_open() and not Game.over:
			Story.last_pick_day = 0  # debug: force a story beat now
			Story.streak = 0
			play_story_beat()
			return
		if fishing_game.active:
			if k == KEY_SPACE or k == KEY_E or k == KEY_ENTER:
				fishing_game.press()
			elif k == KEY_ESCAPE:
				fishing_game.cancel()
			return
		if hud.is_open():
			if hud.is_typing():
				return
			if k >= KEY_1 and k <= KEY_9:
				hud.pick(k - KEY_1)
			elif k == KEY_ESCAPE:
				hud.pick_escape()
			elif (k == KEY_SPACE or k == KEY_ENTER or k == KEY_E) and hud.choice_count() == 1:
				hud.pick(0)
			return
		if k == KEY_M:
			hud.toggle_memory()
		elif k == KEY_SPACE or k == KEY_E or k == KEY_ENTER:
			act()
		elif k >= KEY_1 and k <= KEY_9 and k - KEY_1 < Game.SLOTS.size():
			Game.sel = k - KEY_1
			Game.changed.emit()
		elif k == KEY_SHIFT or k == KEY_C:
			dodge()
		elif k == KEY_Q or k == KEY_TAB:
			Game.sel = (Game.sel + 1) % Game.SLOTS.size()
			Game.changed.emit()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if fishing_game.active:
			fishing_game.press()
			return
		if hud.is_open() or Game.over or _switching:
			return
		var p: Vector2 = world.get_local_mouse_position() / 16.0
		var c := Vector2i(floori(p.x), floori(p.y))
		var actable: bool = world.is_actable(c)
		if c == player.tile or (actable and _adjacent(c, player.tile)):
			if c != player.tile:
				player.face_toward(c)
			act()
			return
		_path = world.find_path(player.tile, c, actable)
		_path_act = c if actable else Vector2i(-1, -1)
		if _path.is_empty():
			_path_act = Vector2i(-1, -1)
			hud.toast("Can't get there.")


# ---------- the Use button ----------

func act() -> void:
	if hud.is_open() or Game.over or _switching or fishing_game.active:
		return
	var c := player.facing_tile()
	var ch: String = world.tile(c)
	var slot: Dictionary = Game.SLOTS[Game.sel]
	if monsters.try_hit(c, slot["id"]):  # monsters.gd: swing at a monster in the way
		return
	var who: String = folk.villager_at(c)
	if who != "":
		folk.talk(who)
		return
	if Game.npc_out() and world.area == "farm" and c == juniper.tile:
		folk.talking = ""
		juniper.dir = OPPOSITE[player.dir]
		talk()
		return
	if ch == "o":
		_use_object(world.object_at(c), slot)
		return
	if ch == "h":
		hud.show_dialog({"title": "Your farmhouse", "text": "Go to bed? The day ends, crops you watered grow overnight, and the shipping bin pays out.",
			"choices": [{"label": "Sleep", "fn": func(): Game.end_day(false)}, {"label": "Not yet", "fn": hud.close_dialog, "esc": true}]})
	elif ch == "b":
		_ship()
	elif ch == "t" or ch == "k":
		_use_on_tree(c, slot)
	elif ch == "r" or ch == "R":
		hud.toast(Mine.use_on_rock(world.area, c, slot))  # mine.gd: rocks and ore
	elif ch == "s":
		_shop()
	elif ch == "w":
		if slot["id"] == "rod":
			start_fishing()
		elif slot["id"] == "can":
			Game.water = Game.max_water
			Game.changed.emit()
			hud.toast("You crack the ice and fill the can." if Game.season() == "winter" else "Watering can filled.")
		else:
			hud.toast("Pick the watering can (2) to fill it here, or the fishing rod to fish.")
	elif ch == "f":
		_use_on_field(c, slot)
	elif ch != "t" and ch != "x" and slot["id"] == "hoe":
		hud.toast("Only the fenced field can be farmed.")
	elif slot["id"] == "rod":
		hud.toast("Face the water to cast your line.")


## The shipping bin takes all your crops. Wood you keep unless you say so (it makes a nice gift for Bram).
func _ship() -> void:
	var n := 0
	for k in Game.CROPS:
		n += Game.inv[k]
		Game.bin[k] += Game.inv[k]
		Game.inv[k] = 0
	n += Fishing.ship_bag(Game.fishing)
	n += Mine.ship_all()  # stone, ore and finds from the forest and the mine
	Game.changed.emit()
	var crops := "Shipped %d item%s. You'll be paid overnight." % [n, "" if n == 1 else "s"] if n > 0 else ""
	var wood: int = Game.inv["wood"]
	if wood <= 0:
		hud.toast(crops if n > 0 else "Nothing to ship yet. Harvest something first.")
		return
	hud.show_dialog({"title": "Shipping bin", "text": (crops + " " if n > 0 else "") +
		"You also have %d wood (%dg each). Ship it?" % [wood, Game.sell_price("wood")],
		"choices": [
			{"label": "Ship all %d wood (%dg)" % [wood, wood * Game.sell_price("wood")], "fn": func():
				ship_wood(wood)
				hud.close_dialog()},
			{"label": "Keep it", "esc": true, "fn": hud.close_dialog}]})


func ship_wood(q: int) -> void:
	q = mini(q, Game.inv["wood"])
	Game.inv["wood"] -= q
	Game.bin["wood"] += q
	Game.changed.emit()
	hud.toast("Shipped %d wood. You'll be paid overnight." % q)


## Trees inside the map's edge can be chopped with the axe (rules in wood.gd).
func _use_on_tree(c: Vector2i, slot: Dictionary) -> void:
	if not Wood.choppable(world.area, c):
		return
	if Wood.is_stump(world.area, c) or slot["id"] == "axe":
		var r := Wood.chop(world.area, c)
		if r["msg"] != "":
			hud.toast(r["msg"])
	else:
		hud.toast("A sturdy tree. Pick the axe (%d) to chop it." % (_slot_index("axe") + 1))


func _slot_index(id: String) -> int:
	for i in Game.SLOTS.size():
		if Game.SLOTS[i]["id"] == id:
			return i
	return -1


## Town objects: buildings, the fountain and well (fill the can), the notice board.
func _use_object(obj: Dictionary, slot: Dictionary) -> void:
	if obj.has("system") and Hooks.use_object(self, obj, slot):  # feature systems (hooks.gd)
		return
	match obj.get("use", ""):
		"water":
			if slot["id"] == "rod":
				hud.toast("No fish in %s. Try the pond or the river." % obj["label"].to_lower())
			elif slot["id"] == "can":
				Game.water = Game.max_water
				Game.changed.emit()
				hud.toast("Watering can filled at %s." % obj["label"].to_lower())
			else:
				hud.toast("%s. Pick the watering can (2) to fill it here." % obj["label"])
		"board":
			hud.show_dialog({"title": obj["label"], "text": "[b]Flower Festival[/b] soon in the square. Bring your best bloom!\n" +
				"[b]Lost:[/b] one locket, silver. Ask Juniper at the seed stall.\n" +
				"[b]Fresh bread[/b] at Mira's cart, 11 to 4 every day.\n" +
				"[b]Mail[/b] goes out with Wren each afternoon.",
				"choices": [{"label": "OK", "fn": hud.close_dialog, "esc": true}]})
		"bench":
			hud.toast("You sit for a moment and watch the fountain. Lovely.")
		"trail":
			hud.toast("Forest trail. Closed for repairs until a later version of the game.")
		"dummy":
			_bonk_dummy(obj)
		"debug":
			if debug:
				debug.use_station(obj)
		_:
			if obj.has("fw") and obj["fh"] >= 4:
				hud.toast("%s. The door is locked for now. (Inside rooms come in a later version.)" % obj["label"])
			else:
				hud.toast(obj["label"])


## Practice on the training dummy (rules in combat.gd): a damage number pops up and it wobbles.
func _bonk_dummy(obj: Dictionary) -> void:
	var r := Combat.bonk_dummy()
	if not r["ok"]:
		return
	var at: Vector2 = (Vector2(obj["at"]) + Vector2(0.5, 1.0)) * 16.0  # world tile size (world.gd T)
	var col := Color(1.0, 0.85, 0.3) if r["crit"] else (Color(1.0, 0.55, 0.45) if r["finisher"] else Color.WHITE)
	Combat.popup(entities, at, str(r["damage"]) + ("!" if r["crit"] or r["finisher"] else ""), col)
	world.wobble_object(obj["at"])
	if r["msg"] != "":
		hud.toast(r["msg"])


func _use_on_field(c: Vector2i, slot: Dictionary) -> void:
	var k := Game.key(c)
	var f = Game.field.get(k)
	if f != null and Game.crop_ready(f):
		Game.inv[f["crop"]] += 1
		var bonus := FarmingSkill.on_harvest(f["crop"])  # farming XP + harvest perks
		Game.notify("harvested", {"crop": f["crop"]})
		hud.toast("Harvested a %s!" % Game.CROPS[f["crop"]]["name"].to_lower() + (" " + bonus if bonus != "" else ""))
		f["crop"] = ""
		f["age"] = 0
		Game.changed.emit()
		return
	match slot["id"]:
		"hoe":
			if f != null and f.get("dead", false):
				if Game.spend(FarmingSkill.till_cost(1)):
					f.erase("dead")
					FarmingSkill.on_clear()
					hud.toast("You clear away the withered plant.")
			elif f != null:
				hud.toast("Something is growing here." if f["crop"] != "" else "Already tilled. Plant some seeds.")
			elif Game.spend(Smithing.hoe_energy(FarmingSkill.till_cost(2))):  # upgraded hoe (smithing.gd)
				Game.field[k] = {"water": Game.rain, "crop": "", "age": 0}
				FarmingSkill.on_till()
		"can":
			if f == null:
				hud.toast("Till the soil with the hoe first.")
			elif Game.water <= 0:
				hud.toast("The can is empty. Fill it at the pond.")
			elif f["water"]:
				hud.toast("Already watered today.")
			else:
				var free := FarmingSkill.free_pour()  # Steady Pour perk: no water, no energy
				if free or Game.spend(1):
					f["water"] = true
					if not free:
						Game.water -= 1
					FarmingSkill.on_water(c, Walker.DIRS[player.dir])
					Game.changed.emit()
		_:
			var crop: String = slot["crop"]
			if f == null:
				hud.toast("Till the soil with the hoe first.")
			elif f["crop"] != "":
				hud.toast("Something is already planted here.")
			elif f.get("dead", false):
				hud.toast("Clear the withered plant with the hoe first.")
			elif not Game.in_season(crop):
				hud.toast("%s only grow in %s. It's %s now." % [slot["name"], Game.seasons_text(crop), Game.season_name()])
			elif Game.inv[slot["id"]] <= 0:
				hud.toast("Out of %s. The stall sells more." % slot["name"].to_lower())
			else:
				Game.inv[slot["id"]] -= 1
				f["crop"] = crop
				f["age"] = 0
				FarmingSkill.on_plant()
				Game.changed.emit()
				hud.toast(_plant_note(crop))


## "Planted corn. Ready in 5 watered days." plus a warning if the season ends first.
func _plant_note(crop: String) -> String:
	var need: int = Game.CROPS[crop]["days"]
	var t := "Planted %s. Ready in %d watered days." % [crop, need]
	var next_season: String = Game.season_of(Game.day + Game.days_left_in_season() + 1)
	if need > Game.days_left_in_season() and not Game.in_season(crop, next_season):
		var left := Game.days_left_in_season()
		t += " Careful: %s ends %s." % [Game.season_name(), "tonight" if left == 0 else "in %d day%s" % [left, "" if left == 1 else "s"]]
	return t


# ---------- shop ----------

func _shop() -> void:
	if not Game.shop_open():
		hud.show_dialog({"title": "Seed stall", "text": "The stall is closed. It opens from 8 AM to 6 PM.",
			"choices": [{"label": "OK", "fn": hud.close_dialog, "esc": true}]})
		return
	var ch := []
	var info_crops: PackedStringArray = []
	for k in Game.CROPS:
		if not Game.in_season(k):
			continue
		var c: Dictionary = Game.CROPS[k]
		var locked: bool = k == "pumpkin" and not Game.shop_pumpkin
		if not locked:
			info_crops.append("%s %dd, %dg" % [c["name"], c["days"], Game.sell_price(k)])
		for q in [1, 5]:
			var cost := SpeechSkill.price(int(c["seed"]) * q)
			ch.append({"label": "%s seeds: not in stock" % c["name"] if locked else "%s seeds x%d  %dg" % [c["name"], q, cost],
				"disabled": locked or Game.gold < cost,
				"fn": func():
					Game.buy_seeds(k, q)
					hud.toast("Bought %d %s seed%s." % [q, k, "" if q == 1 else "s"])
					_shop()})
	if Game.max_water < 40 + int(Game.skills["applied"]["max_water"]) + Smithing.water_bonus():
		ch.append({"label": "Big watering can  %dg" % SpeechSkill.price(250), "disabled": Game.gold < SpeechSkill.price(250), "fn": func():
			Game.buy_big_can()
			hud.toast("Your can now holds %d waterings." % Game.max_water)
			_shop()})
	ch.append({"label": "Leave", "fn": hud.close_dialog, "esc": true})
	var coming: PackedStringArray = []
	var next_season: String = Game.season_of(Game.day + Game.days_left_in_season() + 1)
	for k in Game.CROPS:
		if Game.in_season(k, next_season) and not Game.in_season(k):
			coming.append(Game.CROPS[k]["name"].to_lower())
	var info := "You have [b]%dg[/b]. %s seeds (days to grow, sell price): %s." % [Game.gold, Game.season_name(), ", ".join(info_crops)]
	if not coming.is_empty():
		info += "\nComing in %s: %s." % [next_season.capitalize(), ", ".join(coming)]
	hud.show_dialog({"title": "Seed stall", "text": info, "choices": ch})


# ---------- Juniper ----------

func _ctx() -> Dictionary:
	return {"day": Game.day, "season": Game.season_name(), "time_of_day": Game.time_of_day(),
		"weather": Game.weather_word(), "location": "town, near the seed stall",
		"player_name": Game.PLAYER_NAME, "town_name": "Willowbrook"}.merged(SpeechSkill.ai_ctx("juniper"))


## Ask the model for a line. Falls back to the scripted line if the AI is off or fails.
func _ai_line(prompt: String, fallback: String) -> String:
	if not ai_ok:
		return fallback
	brain.memory = Game.juniper_memory
	hud.set_thinking(true)
	var r: Dictionary = await brain.say(prompt, _ctx())
	hud.set_thinking(false)
	Game.changed.emit()  # the model may have added a note
	if r.get("source", "") == "model":
		return r["line"]
	return fallback


func talk() -> void:
	Game.notify("talked", {"who": "juniper"})
	var first: bool = Game.npc["talked_day"] != Game.day
	var met: bool = Game.npc["met"]
	if first:
		Game.npc["talked_day"] = Game.day
		Game.befriend(SpeechSkill.talk_friend(4))
		SpeechSkill.on_talk("juniper")
	var line := lines.greet()
	_talk_menu(line, true)
	if met and ai_ok:
		var ai := await _ai_line("[EVENT] %s walks up to say hello. Greet them in one or two sentences; you may mention something you remember." % Game.PLAYER_NAME, line)
		_talk_menu(ai)


func _talk_menu(text: String, _first := false) -> void:
	var ch := []
	ch.append({"label": "Chat", "fn": _on_chat})
	if Game.npc["quest"] == "active" and Game.inv["carrot"] >= 3:
		ch.append({"label": "Hand over 3 carrots", "fn": _on_quest_done})
	var gifts := {}
	for k in Game.CROPS:
		gifts[k] = true
	for k in JuniperLines.GIFTS:
		gifts[k] = true
	var crops := Game.giftable(gifts)
	if not crops.is_empty() and SpeechSkill.can_gift(Game.npc):
		ch.append({"label": "Give a gift", "fn": func(): _gift_menu(crops)})
	ch.append_array(Hooks.talk_choices("juniper"))  # feature systems (quests...)
	ch.append({"label": "Goodbye", "esc": true, "fn": func():
		brain.end_conversation()
		hud.close_dialog()})
	hud.show_dialog({"npc": true, "text": text, "choices": ch, "input": ai_ok})


func _on_chat() -> void:
	SpeechSkill.on_chat("juniper")
	var r := lines.chat()
	if r["event"] == "quest_offer":
		hud.show_dialog({"npc": true, "text": r["text"], "choices": [
			{"label": "Sure, I'll grow some", "fn": func():
				Game.npc["quest"] = "active"
				Game.remember("You asked %s to bring you 3 carrots for soup, and they said yes." % Game.PLAYER_NAME, "quest")
				_talk_menu("You're the best. Carrot seeds are at the stall, and they take four days.")},
			{"label": "Maybe later", "fn": func(): _talk_menu("No worries. The offer's open.")}]})
		return
	if r["event"] == "seeds" or not ai_ok:
		_talk_menu(r["text"])
		return
	_talk_menu(await _ai_line("[EVENT] %s wants to chat for a minute. Make small talk about your day, the town, or something you remember." % Game.PLAYER_NAME, r["text"]))


func _gift_menu(crops: Array) -> void:
	var ch := []
	for k in crops:
		ch.append({"label": SpeechSkill.gift_label(k, JuniperLines.GIFTS), "fn": func(): _give(k)})
	ch.append({"label": "Never mind", "esc": true, "fn": func(): _talk_menu("Hm?")})
	hud.show_dialog({"npc": true, "text": "What do you want to give her?", "choices": ch})


func _give(item: String) -> void:
	Game.notify("gift", {"who": "juniper", "item": item})
	var scripted := lines.gift(item)
	var fact: String = Game.npc["log"][0]["text"]
	_talk_menu(scripted)
	if ai_ok:
		_talk_menu(await _ai_line("[EVENT] %s React to this in character." % fact, scripted))


func _on_quest_done() -> void:
	Game.inv["carrot"] -= 3
	var pay := SpeechSkill.quest_gold(150)
	Game.gold += pay
	Game.befriend(16)
	Game.npc["quest"] = "done"
	SpeechSkill.on_quest("juniper")
	Game.remember("%s brought you the 3 carrots you asked for. You paid them %d gold." % [Game.PLAYER_NAME, pay], "questdone")
	Gossip.start("juniper", "%s grew carrots for Juniper's soup, and the whole stall smells wonderful" % Game.PLAYER_NAME, "you grew the carrots for Juniper's soup")
	var scripted := "Perfect, they're beautiful! Here's %d gold, and you're getting the first bowl of soup." % pay
	_talk_menu(scripted)
	if ai_ok:
		_talk_menu(await _ai_line("[EVENT] %s just handed you the 3 carrots. You paid them %d gold. Thank them." % [Game.PLAYER_NAME, pay], scripted))


func _on_player_said(text: String) -> void:
	if folk.talking != "":
		folk.on_player_said(text)
		return
	if not ai_ok or brain.busy:
		return
	SpeechSkill.on_typed("juniper")
	_talk_menu("[i]You: %s[/i]" % text.replace("[", "[lb]"))
	_talk_menu(await _ai_line(text, "Hm? Sorry, I was miles away. Say that again?"))


# ---------- story director (res://addons/story_director) ----------

## Ask the director for this morning's beat and play it. Quiet day: just close the dialog.
## The director uses the same AI as the villagers (whatever F2 picked), or its fallback.
func play_story_beat() -> void:
	Story.backend = brain.backend
	Story.use_ai = ai_ok
	if Story.use_ai:
		hud.show_dialog({"title": "Day %d" % Game.day, "text": "", "center": true, "choices": []})
		hud.set_thinking(true, "The day is getting started...")
	var pick: Dictionary = await Story.choose_next()
	hud.set_thinking(false)
	if pick.is_empty():
		hud.close_dialog()
		return
	_show_beat(pick["beat"], pick["text"])


func _show_beat(beat: Dictionary, text: String) -> void:
	var ch := []
	var opts: Array = Story.choices_for(beat)
	for i in opts.size():
		ch.append({"label": opts[i]["label"], "disabled": opts[i]["disabled"], "fn": func():
			var out: Dictionary = Story.resolve(beat["id"], i)
			if out["text"] == "":
				hud.close_dialog()
				return
			hud.show_dialog({"title": beat["title"], "text": out["text"], "center": true,
				"choices": [{"label": "OK", "fn": hud.close_dialog, "esc": true}]})})
	hud.show_dialog({"title": beat["title"], "text": text, "center": true, "choices": ch})


# ---------- day end ----------

func _on_day_ended(s: Dictionary) -> void:
	if fishing_game.active:
		fishing_game.cancel()
	_path.clear()
	_path_act = Vector2i(-1, -1)
	go_to_area("farm", Vector2i(3, 4))
	juniper.place(Vector2i(15, 6))
	brain.end_conversation()
	folk.reset_positions()
	if s["over"]:
		_end_screen(s)
		return
	var out: PackedStringArray = []
	if s["passed_out"]:
		out.append("You passed out at 2 AM. Someone carried you home%s." % (" and charged %dg for the trouble" % s["lost"] if s["lost"] > 0 else ""))
	else:
		out.append("You slept well.")
	if s["earn"] > 0:
		out.append("Shipped %s for [b]%dg[/b]." % [", ".join(s["sold"]), s["earn"]])
	else:
		out.append("Nothing was shipped.")
	out.append("%d crop%s grew overnight%s. %d ready to harvest." % [s["grew"], "" if s["grew"] == 1 else "s",
		(", %d didn't (no water)" % s["dry"]) if s["dry"] > 0 else "", s["ready"]])
	if s.get("new_season", "") != "":
		out.append("[b]%s has arrived![/b]%s" % [Game.season_name(), (" %d crop%s that don't grow in %s withered. Clear them with the hoe." % [s["withered"],
			"" if s["withered"] == 1 else "s", Game.season_name()]) if s["withered"] > 0 else ""])
	elif Game.days_left_in_season() == 0:
		out.append("Last day of %s. Tonight, crops that don't grow in %s will wither." % [Game.season_name(), Game.season_of(Game.day + 1).capitalize()])
	if s.get("regrown", 0) > 0:
		out.append("%d tree%s grew back from the stumps." % [s["regrown"], "" if s["regrown"] == 1 else "s"])
	var wet := "snowing" if Game.season() == "winter" else "raining"
	out.append(("It's %s today, so every tilled tile is already watered." % wet) if Game.rain else "It's sunny today.")
	hud.show_dialog({"title": "Day %d done" % s["ended"], "text": "\n".join(out), "center": true,
		"choices": [{"label": "Start day %d" % Game.day, "fn": play_story_beat, "esc": true}]})


func _end_screen(s: Dictionary = {}) -> void:
	var h := Game.hearts()
	var win := Game.gold >= Game.GOAL
	var note := "\"Two weeks, and it already feels like you've always been here. Same time next season?\"" if h >= 3 else (
		"\"Nice work this season, farmer. Come by the stall sometime.\"" if h >= 1 else "\"Oh, the new farmer! I hardly saw you this season.\"")
	var head := ("You saved [b]%dg[/b], past the %dg goal." if win else "You ended with [b]%dg[/b] of the %dg goal.") % [Game.gold, Game.GOAL]
	var next := ""
	if s.get("new_season", "") != "":
		next = "\n\nIf you keep playing, %s starts tomorrow.%s" % [Game.season_name(), (" %d crop%s that don't grow in %s withered overnight." % [
			s["withered"], "" if s["withered"] == 1 else "s", Game.season_name()]) if int(s.get("withered", 0)) > 0 else ""]
	hud.show_dialog({"title": "You made it!" if win else "Your first two seasons are over", "center": true,
		"text": "%s You shipped %d crops in total.\n\nJuniper left a note on your door: %s%s" % [head, Game.stats["shipped"], note, next],
		"choices": [
			{"label": "Keep playing", "fn": func():
				Game.over = false
				Game.endless = true
				Game.save_game()
				hud.close_dialog()},
			{"label": "Play again", "fn": func():
				Game.delete_save()
				Game.new_game()
				Game.save_game()
				go_to_area("farm", Vector2i(3, 4))
				juniper.place(Vector2i(15, 6))
				folk.reset_positions()
				hud.close_dialog()}]})
	Game.paused = true


# ---------- AI settings (F2) ----------

func _load_ai_settings() -> void:
	if FileAccess.file_exists(AI_SETTINGS_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(AI_SETTINGS_PATH))
		if typeof(d) == TYPE_DICTIONARY and AI_MODES.has(d.get("mode", "")):
			ai_mode = d["mode"]
			ai_model = String(d.get("model", AI_MODES[ai_mode]["model"]))


func _cycle_ai() -> void:
	var keys := AI_MODES.keys()
	ai_mode = keys[(keys.find(ai_mode) + 1) % keys.size()]
	ai_model = AI_MODES[ai_mode]["model"]
	var f := FileAccess.open(AI_SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"mode": ai_mode, "model": ai_model}))
	_apply_ai(true)


func _apply_ai(announce: bool) -> void:
	ai_ok = false
	if ai_mode != "built-in":
		builtin.stop()  # frees the memory the model was using
	if ai_mode == "off":
		hud.set_ai_status("AI: off (scripted lines)")
		if announce:
			hud.toast("AI off. The villagers use their scripted lines.")
		return
	if ai_mode == "built-in":
		_apply_builtin(announce)
		return
	_use_backend(backend)
	backend.base_url = AI_MODES[ai_mode]["url"]
	backend.model = ai_model
	backend.timeout_sec = 30.0
	hud.set_ai_status("AI: checking %s..." % AI_MODES[ai_mode]["label"])
	var ok: bool = await backend.check_health()
	ai_ok = ok
	hud.set_ai_status("AI: %s connected" % AI_MODES[ai_mode]["label"] if ok else "AI: %s not found (scripted lines)" % AI_MODES[ai_mode]["label"])
	if announce:
		hud.toast("The villagers' AI is on. You can type to them." if ok else "No model server at %s. Using scripted lines." % backend.base_url)


## Point every villager's brain (Juniper and the townsfolk) at one backend.
func _use_backend(b: LlmBackend) -> void:
	brain.backend = b
	if folk:
		for id in folk.brains:
			folk.brains[id].backend = b


## Built-in: the game runs the model itself. First time, it offers a one-time download.
func _apply_builtin(announce: bool) -> void:
	_use_backend(builtin)
	if builtin.installing:
		return  # the download already running reports its own progress
	if not builtin.is_installed():
		hud.set_ai_status("AI: built-in, not set up")
		if not announce:
			return  # don't pop a question at startup; F2 again asks
		var parts := builtin.missing_parts()
		hud.show_dialog({"title": "Juniper's AI", "text": "Juniper's AI runs right on this computer. It needs a one-time download of %s. Download now? You can keep playing while it downloads." % " and ".join(parts),
			"choices": [
				{"label": "Download", "fn": func():
					hud.close_dialog()
					_install_builtin()},
				{"label": "Not now", "esc": true, "fn": func(): hud.close_dialog()},
			]})
		return
	await _start_builtin(announce)


func _install_builtin() -> void:
	var ok: bool = await builtin.install()
	if ai_mode != "built-in":
		return
	if not ok:
		hud.toast("The AI download didn't finish (%s). The villagers use their scripted lines; F2 round to built-in to try again." % builtin.last_error)
		return
	await _start_builtin(true)


func _start_builtin(announce: bool) -> void:
	builtin.timeout_sec = 60.0
	var ok: bool = await builtin.start()
	if ai_mode != "built-in":
		builtin.stop()
		return
	ai_ok = ok
	hud.set_ai_status("AI: built-in ready" if ok else "AI: built-in failed (scripted lines)")
	if announce:
		hud.toast("The villagers' AI is on. You can type to them." if ok else "The built-in model didn't start (%s). Using scripted lines." % builtin.last_error)


# ---------- fishing (rules and fish in fishing.gd, the minigame in fishing_minigame.gd) ----------

## Cast at the water the player is facing. Costs a little energy; the fish is picked now
## (by spot, time, season and rain) and the minigame decides if you land it.
func start_fishing() -> void:
	var spot := Fishing.spot_for(world.area)
	if spot == "":
		hud.toast("No fish here.")
		return
	var season := Fishing.current_season()
	var winter := season == "winter"
	var rain := Game.rain and not winter  # snow doesn't bring out the rain fish
	var id := Fishing.pick(spot, Game.minute, season, rain)
	if id == "":
		hud.toast("Nothing is biting under the ice right now." if winter else "Nothing is biting right now.")
		return
	if not Game.spend(ExplorationSkill.cast_energy(Fishing.CAST_ENERGY) + (ExplorationSkill.ice_energy(Fishing.ICE_EXTRA) if winter else 0)):
		return
	ExplorationSkill.on_cast()
	if winter:
		hud.toast("You chip a hole in the ice and drop your line in.")
	_path.clear()
	_path_act = Vector2i(-1, -1)
	fishing_game.start(id, int(Fishing.FISH[id]["level"]), Fishing.SPOT_NAMES[spot],
		Fishing.hint(spot, Game.minute, season, rain))


func _on_fish_done(id: String, caught: bool, reason: String) -> void:
	if not caught:
		hud.toast(reason)
		return
	var f: Dictionary = Fishing.FISH[id]
	var first := Fishing.add_catch(Game.fishing, id)
	Game.notify("fish_caught", {"fish": id, "level": int(f["level"])})
	ExplorationSkill.on_catch(int(f["level"]))
	var where: String = Fishing.SPOT_NAMES[f["spot"]]
	if int(Game.fishing["caught"].values().reduce(func(a, b): return a + b, 0)) == 1:
		Game.remember_for("bram", "%s caught their very first fish, a %s, at %s." % [Game.PLAYER_NAME, f["name"].to_lower(), where], "fish")
	if int(f["level"]) >= 3:
		Game.remember_for("bram", "%s landed a %s at %s. That's a rare one; you've seen only a few in your life." % [Game.PLAYER_NAME, f["name"], where], "rarefish")
		Gossip.start("bram", "%s landed a %s at %s" % [Game.PLAYER_NAME, f["name"], where], "you landed a %s" % f["name"])
	Game.changed.emit()
	hud.show_dialog({"title": "You caught a %s!%s" % [f["name"], "  (new!)" if first else ""], "center": true,
		"text": "It sells for [b]%dg[/b] at the shipping bin. You've caught %d so far." % [ExplorationSkill.fish_price(int(f["sell"])), Game.fishing["caught"][id]],
		"choices": [{"label": "Nice", "fn": hud.close_dialog, "esc": true}]})
