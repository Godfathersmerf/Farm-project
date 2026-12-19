## Smithing: the town forge, smelting ore into bars, tool and weapon upgrades, farm sprinklers and
## villager orders. Plugs in through hooks.gd (attach / input / use_object / overnight / on_event /
## new_state / debug_command / debug_help). Design: docs/design/quests/smith.md, jobs.md (Smith).
##
## Unlocks (quest rewards, BUILD_PLAN.md):
##   forge        the forge in the square is lit; the weapon gets its first upgrade for free
##   smelting     smelt ore into bars; upgrade the axe, pickaxe and weapon
##   sprinklers   craft sprinklers; upgrade the hoe and watering can
##   order_board  villagers post orders at the forge; regulars pay more
##
## Tool levels: 0 plain, 1 copper, 2 iron. What each level does (read at the use sites):
##   axe     one swing fewer per tree per level (wood.gd)          Smithing.axe_swings(base)
##   pick    one hit fewer per rock per level (mine.gd)            Smithing.pick_hits(base)
##   hoe     tilling costs one energy less per level (main.gd)     Smithing.hoe_energy(base)
##   can     +10 water per level, added to Game.max_water once,    Smithing.water_bonus()
##           like the skill framework's shared stats (skills.gd apply_stats)
##   weapon  x1.25 / x1.5 damage (combat.gd roll_damage)           Smithing.weapon_mult()
##
## Saved state (Hooks.state("smithing"), JSON):
##   {"levels": {tool: level}, "water_applied": n, "sprinklers": ["x,y", ...] (farm tiles),
##    "orders": [{"i": index into ORDERS, "due": day}], "next_order": i, "filled": {who: n},
##    "smelted": {bar: n}, "crafted": n}
##
## Events fired: smelted {bar, n}, upgraded {tool, level}, crafted {item}, order_done {who}.
class_name Smithing
extends RefCounted

const ID := "smithing"
const T := 16  # world tile size (world.gd)

## What a bar is made of. Wood is the fuel.
const BARS := {
	"copper_bar": {"ore": "copper", "ore_n": 2, "wood": 1},
	"iron_bar": {"ore": "iron", "ore_n": 2, "wood": 1},
}

## Upgradable tools: display name and the unlock that opens their upgrades at the forge.
const TOOLS := {
	"axe": {"name": "Axe", "unlock": "smelting"},
	"pick": {"name": "Pickaxe", "unlock": "smelting"},
	"hoe": {"name": "Hoe", "unlock": "sprinklers"},
	"can": {"name": "Watering can", "unlock": "sprinklers"},
	"weapon": {"name": "Weapon", "unlock": "forge"},
}
const LEVEL_NAMES := ["Plain", "Copper", "Iron"]
const MAX_LEVEL := 2
## Cost of reaching level i (index 0 unused).
const UPGRADE_COST := [{}, {"bar": "copper_bar", "n": 3, "gold": 150}, {"bar": "iron_bar", "n": 3, "gold": 300}]
const CAN_PER_LEVEL := 10
const WEAPON_MULT := [1.0, 1.25, 1.5]

const SPRINKLER_COST := {"copper_bar": 1, "iron_bar": 1}
## A sprinkler waters the 8 tiles around it.
const AROUND := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]

## XP for the skills each activity uses (jobs.md: smelting, forging, upgrading, filling an order).
const XP := {"smelt": 2, "upgrade": 10, "craft": 5, "order": 8}

## Orders villagers post on the board, in this order (authored, not random). One open order per
## villager, at most MAX_OPEN at once, a new one each morning. "days": how long they'll wait.
const MAX_OPEN := 2
const REGULAR_BONUS := 0.1  # +10% pay per order already filled for that villager, up to 3
const ORDERS := [
	{"who": "bram", "item": "iron_bar", "n": 2, "days": 3, "pay": 240, "friend": 8,
		"what": "iron fittings for the rowboat",
		"thanks": "Iron fittings! Proper ones. She'll float straight for another forty years."},
	{"who": "mira", "item": "copper_bar", "n": 2, "days": 3, "pay": 130, "friend": 8,
		"what": "copper for a new caramel pan",
		"thanks": "Oh, it's beautiful copper. My caramel won't scorch ever again. Thank you, dear!"},
	{"who": "wren", "item": "copper_bar", "n": 1, "days": 2, "pay": 70, "friend": 6,
		"what": "a copper hinge for the post office mailbox",
		"thanks": "A new hinge! No more squeaking every time someone posts a letter. Everyone will notice!"},
	{"who": "juniper", "item": "sprinkler", "n": 1, "days": 4, "pay": 260, "friend": 10,
		"what": "a sprinkler for the seed beds",
		"thanks": "A sprinkler of my very own! Grandma would have loved this. The seed beds thank you too."},
	{"who": "bram", "item": "copper_bar", "n": 3, "days": 4, "pay": 190, "friend": 6,
		"what": "copper rivets for a hull patch",
		"thanks": "Good rivets. I can hear the patch holding already."},
	{"who": "mira", "item": "iron_bar", "n": 1, "days": 3, "pay": 125, "friend": 6,
		"what": "an iron latch for the bakery oven",
		"thanks": "The oven door shuts! You've saved me a burnt sleeve a day."},
	{"who": "wren", "item": "iron_bar", "n": 2, "days": 4, "pay": 240, "friend": 8,
		"what": "an iron hook for the mail bell",
		"thanks": "The mail bell's back up! The whole square heard it ring this morning."},
	{"who": "juniper", "item": "copper_bar", "n": 2, "days": 3, "pay": 130, "friend": 6,
		"what": "copper for a trowel and a watering spout",
		"thanks": "Shiny! The seedlings will think it's a holiday."},
]


static func _g() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Game")


static func new_state() -> Dictionary:
	return {"levels": {}, "water_applied": 0, "sprinklers": [], "orders": [], "next_order": 0,
		"filled": {}, "smelted": {}, "crafted": 0}


static func st() -> Dictionary:
	var s: Dictionary = Hooks.state(ID)
	for k in new_state():  # older saves of this system get the newer keys
		if not s.has(k):
			s[k] = new_state()[k]
	return s


static func forge_lit() -> bool:
	return Hooks.unlocked("forge")


static func _name(item: String) -> String:
	return String(_g().GOODS[item]["name"]) if _g().GOODS.has(item) else item


static func _plural(item: String, n: int) -> String:
	var s := _name(item).to_lower()
	return "%d %s" % [n, s if n == 1 else s + "s"]


# ---------- tool levels and their effects ----------

## 0 plain, 1 copper, 2 iron.
static func tool_level(id: String) -> int:
	return int(st()["levels"].get(id, 0))


static func tool_name(id: String, level: int = -1) -> String:
	var lv := tool_level(id) if level < 0 else level
	var base: String = TOOLS[id]["name"] if TOOLS.has(id) else id
	return base if lv <= 0 else "%s %s" % [LEVEL_NAMES[lv], base.to_lower()]


## Axe swings to fell a tree (wood.gd): one fewer per level, at least 1.
static func axe_swings(base: int) -> int:
	return maxi(1, base - tool_level("axe"))


## Pickaxe hits to break a rock (mine.gd): one fewer per level, at least 1.
static func pick_hits(base: int) -> int:
	return maxi(1, base - tool_level("pick"))


## Energy to till a tile (main.gd): one less per level.
static func hoe_energy(base: int) -> int:
	return maxi(0, base - tool_level("hoe"))


## Extra watering can capacity already added to Game.max_water (the big can keeps it on top).
static func water_bonus() -> int:
	return int(st()["water_applied"])


## Weapon damage multiplier (combat.gd roll_damage).
static func weapon_mult() -> float:
	return float(WEAPON_MULT[clampi(tool_level("weapon"), 0, MAX_LEVEL)])


## Adds the can's capacity bonus to Game.max_water, only the change since last time (like Skills.apply_stats).
static func apply_water() -> void:
	var g := _g()
	var s := st()
	var want := tool_level("can") * CAN_PER_LEVEL
	var d := want - int(s["water_applied"])
	if d == 0:
		return
	g.max_water += d
	g.water = clampi(int(g.water) + maxi(d, 0), 0, int(g.max_water))
	s["water_applied"] = want


## Set a tool's level and apply it (used by upgrade(), the forge unlock and debug).
static func set_level(id: String, level: int) -> void:
	st()["levels"][id] = clampi(level, 0, MAX_LEVEL)
	if id == "can":
		apply_water()
	_g().notify("upgraded", {"tool": id, "level": tool_level(id)})
	_g().changed.emit()


# ---------- smelting ----------

## "" if you can smelt one `bar` now, else why not.
static func why_not_smelt(bar: String) -> String:
	if not BARS.has(bar):
		return "There's no such bar."
	if not forge_lit():
		return "The forge is cold."
	if not Hooks.unlocked("smelting"):
		return "You don't know how to smelt ore yet."
	var b: Dictionary = BARS[bar]
	var g := _g()
	if int(g.inv.get(b["ore"], 0)) < int(b["ore_n"]):
		return "You need %d %s." % [b["ore_n"], _name(b["ore"]).to_lower()]
	if int(g.inv.get("wood", 0)) < int(b["wood"]):
		return "You need %d wood for the fire." % b["wood"]
	return ""


## Smelt up to n bars (stops when the ore or wood runs out). Returns how many were made.
static func smelt(bar: String, n: int = 1) -> int:
	var made := 0
	var g := _g()
	while made < n and why_not_smelt(bar) == "":
		var b: Dictionary = BARS[bar]
		g.inv[b["ore"]] = int(g.inv[b["ore"]]) - int(b["ore_n"])
		g.inv["wood"] = int(g.inv["wood"]) - int(b["wood"])
		g.inv[bar] = int(g.inv.get(bar, 0)) + 1
		made += 1
	if made > 0:
		var sm: Dictionary = st()["smelted"]
		sm[bar] = int(sm.get(bar, 0)) + made
		Skills.add_xp("exploration", XP["smelt"] * made, "smelting")
		g.notify("smelted", {"bar": bar, "n": made})
		g.changed.emit()
	return made


# ---------- upgrades ----------

## {"bar", "n", "gold"} for the next level of a tool, or {} if it's at the top.
static func upgrade_cost(id: String) -> Dictionary:
	var lv := tool_level(id)
	return {} if lv >= MAX_LEVEL else UPGRADE_COST[lv + 1]


static func why_not_upgrade(id: String) -> String:
	if not TOOLS.has(id):
		return "There's no such tool."
	if not forge_lit():
		return "The forge is cold."
	if not Hooks.unlocked(TOOLS[id]["unlock"]):
		return "You don't know how to work that yet."
	var c := upgrade_cost(id)
	if c.is_empty():
		return "It's as good as it gets."
	var g := _g()
	if int(g.inv.get(c["bar"], 0)) < int(c["n"]):
		return "You need %s." % _plural(c["bar"], c["n"])
	if int(g.gold) < int(c["gold"]):
		return "You need %dg." % c["gold"]
	return ""


## Pay for and do the next upgrade of a tool. True if it happened.
static func upgrade(id: String) -> bool:
	if why_not_upgrade(id) != "":
		return false
	var c := upgrade_cost(id)
	var g := _g()
	g.inv[c["bar"]] = int(g.inv[c["bar"]]) - int(c["n"])
	g.gold -= int(c["gold"])
	Skills.add_xp("combat", XP["upgrade"], "forging")
	set_level(id, tool_level(id) + 1)
	return true


## What an upgrade does, for the forge menu and toasts.
static func effect_text(id: String, level: int) -> String:
	match id:
		"axe": return "fells a tree in %d fewer swing%s" % [level, "" if level == 1 else "s"]
		"pick": return "breaks a rock in %d fewer hit%s" % [level, "" if level == 1 else "s"]
		"hoe": return "tills for %d less energy" % level
		"can": return "holds %d more water" % (level * CAN_PER_LEVEL)
		"weapon": return "hits %d%% harder" % int(round((float(WEAPON_MULT[level]) - 1.0) * 100))
	return ""


# ---------- sprinklers ----------

static func why_not_craft() -> String:
	if not forge_lit():
		return "The forge is cold."
	if not Hooks.unlocked("sprinklers"):
		return "You don't know how to make a sprinkler yet."
	for k in SPRINKLER_COST:
		if int(_g().inv.get(k, 0)) < int(SPRINKLER_COST[k]):
			return "You need %s." % _plural(k, SPRINKLER_COST[k])
	return ""


static func craft_sprinkler() -> bool:
	if why_not_craft() != "":
		return false
	var g := _g()
	for k in SPRINKLER_COST:
		g.inv[k] = int(g.inv[k]) - int(SPRINKLER_COST[k])
	g.inv["sprinkler"] = int(g.inv.get("sprinkler", 0)) + 1
	st()["crafted"] = int(st()["crafted"]) + 1
	Skills.add_xp("farming", XP["craft"], "sprinkler")
	Skills.add_xp("combat", 2, "forging")
	g.notify("crafted", {"item": "sprinkler"})
	g.changed.emit()
	return true


static func sprinklers() -> Array:
	return st()["sprinklers"]


static func has_sprinkler(c: Vector2i) -> bool:
	return sprinklers().has(tile_key(c))


## "x,y", the same key as Game.key() / Game.field (a class_name script can't name the autoload).
static func tile_key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


## "" if a sprinkler can go on this farm tile: field soil with nothing growing on it.
static func why_not_place(c: Vector2i) -> String:
	if Areas.ground("farm", c) != "f":
		return "Sprinklers go in the field."
	if has_sprinkler(c):
		return "There's a sprinkler here already."
	var f = _g().field.get(tile_key(c))
	if f != null and (String(f["crop"]) != "" or f.get("dead", false)):
		return "Something is growing here."
	if int(_g().inv.get("sprinkler", 0)) <= 0:
		return "You don't have a sprinkler. Make one at the forge."
	return ""


## Put a sprinkler from the bag on a field tile. Its own tile stops being farmland.
static func place_sprinkler(c: Vector2i) -> bool:
	if why_not_place(c) != "":
		return false
	var g := _g()
	g.inv["sprinkler"] = int(g.inv["sprinkler"]) - 1
	g.field.erase(tile_key(c))
	sprinklers().append(tile_key(c))
	g.changed.emit()
	return true


static func pick_up_sprinkler(c: Vector2i) -> bool:
	if not has_sprinkler(c):
		return false
	sprinklers().erase(tile_key(c))
	_g().inv["sprinkler"] = int(_g().inv.get("sprinkler", 0)) + 1
	_g().changed.emit()
	return true


## Water the tilled tiles around every sprinkler. Returns how many tiles got watered.
static func water_from_sprinklers() -> int:
	var g := _g()
	var n := 0
	for k in sprinklers():
		var p := String(k).split(",")
		var c := Vector2i(int(p[0]), int(p[1]))
		for d in AROUND:
			var f = g.field.get(tile_key(c + d))
			if f != null and not f["water"]:
				f["water"] = true
				n += 1
	return n


# ---------- orders ----------

static func open_orders() -> Array:
	return st()["orders"]


static func order_info(o: Dictionary) -> Dictionary:
	return ORDERS[int(o["i"]) % ORDERS.size()]


## What this villager pays now: regulars (orders already filled) pay more.
static func order_pay(o: Dictionary) -> int:
	var info := order_info(o)
	var times := mini(3, int(st()["filled"].get(info["who"], 0)))
	var mult := 1.0 + (REGULAR_BONUS * times if Hooks.unlocked("order_board") else 0.0)
	return int(round(int(info["pay"]) * mult))


## Post the next authored order (skipping villagers who already wait on one, and sprinkler
## orders before sprinklers are known). Returns the new order or {}.
static func post_order() -> Dictionary:
	var s := st()
	if open_orders().size() >= MAX_OPEN:
		return {}
	var waiting := {}
	for o in open_orders():
		waiting[order_info(o)["who"]] = true
	for step in ORDERS.size():
		var i := (int(s["next_order"]) + step) % ORDERS.size()
		var info: Dictionary = ORDERS[i]
		if waiting.has(info["who"]):
			continue
		if info["item"] == "sprinkler" and not Hooks.unlocked("sprinklers"):
			continue
		var o := {"i": i, "due": int(_g().day) + int(info["days"])}
		open_orders().append(o)
		s["next_order"] = (i + 1) % ORDERS.size()
		_g().remember_for(info["who"], "You asked %s to forge %s (%s) by day %d." % [
			_g().PLAYER_NAME, info["what"], _plural(info["item"], info["n"]), o["due"]], "smith_order")
		return o
	return {}


## "" if you can fill open order number idx now, else why not.
static func why_not_fill(idx: int) -> String:
	if idx < 0 or idx >= open_orders().size():
		return "No such order."
	var o: Dictionary = open_orders()[idx]
	var info := order_info(o)
	if int(_g().day) > int(o["due"]):
		return "Too late for that one."
	if int(_g().inv.get(info["item"], 0)) < int(info["n"]):
		return "You need %s." % _plural(info["item"], info["n"])
	return ""


## Hand over an order's items: gold, friendship, a memory and a bit of gossip. Returns the
## toast to show ("" if it couldn't be filled).
static func fill_order(idx: int) -> String:
	if why_not_fill(idx) != "":
		return ""
	var g := _g()
	var o: Dictionary = open_orders()[idx]
	var info := order_info(o)
	var who: String = info["who"]
	var pay := order_pay(o)
	g.inv[info["item"]] = int(g.inv[info["item"]]) - int(info["n"])
	g.gold += pay
	g.stats["earned"] = int(g.stats.get("earned", 0)) + pay
	g.befriend_id(who, int(info["friend"]))
	open_orders().remove_at(idx)
	st()["filled"][who] = int(st()["filled"].get(who, 0)) + 1
	Skills.add_xp("speech", XP["order"], "order")
	g.remember_for(who, "%s forged %s for you, right on time." % [g.PLAYER_NAME, info["what"]], "smith_order_done")
	Gossip.start(who, "%s forged %s for %s" % [g.PLAYER_NAME, info["what"], Cast.display_name(who)],
		"you forged %s for %s" % [info["what"], Cast.display_name(who)])
	g.notify("order_done", {"who": who})
	g.changed.emit()
	return "%s: \"%s\" (+%dg)" % [Cast.display_name(who), info["thanks"], pay]


## Overnight: orders past their due day are dropped (a small note, no penalty), then one new one.
static func _orders_overnight() -> void:
	var g := _g()
	var keep := []
	for o in open_orders():
		if int(o["due"]) >= int(g.day):
			keep.append(o)
		else:
			var info := order_info(o)
			g.remember_for(info["who"], "You found someone else for %s when %s's order ran late. No hard feelings." % [
				info["what"], g.PLAYER_NAME], "smith_order_missed")
	st()["orders"] = keep
	if Hooks.unlocked("order_board"):
		post_order()


# ---------- hooks.gd ----------

## After the day ends (Game.end_day): the day has already moved on, field water was reset and rain
## applied, so watering here means the new day's tiles start watered and grow tonight.
static func overnight() -> void:
	water_from_sprinklers()
	_orders_overnight()


static func on_event(name: String, data: Dictionary) -> void:
	if name != "unlocked":
		return
	match String(data.get("id", "")):
		"forge":  # Ch1 reward: the forge, and the first weapon upgrade
			if tool_level("weapon") < 1:
				set_level("weapon", 1)
		"order_board":
			if open_orders().is_empty():
				post_order()


static func attach(main: Node) -> void:
	var v: Node2D = load("res://scripts/smithing_view.gd").new()
	v.main = main
	main.world.add_child(v)
	main.world.move_child(v, 0)  # over the ground and field, under the characters


## Use on the farm field: a placed sprinkler (pick it up), or bare soil while carrying one (place it).
static func input(main: Node, event: InputEvent) -> bool:
	if main.world.area != "farm" or main.hud.is_open() or _g().over or main._switching or main.fishing_game.active:
		return false
	var c := Vector2i(-1, -1)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_SPACE, KEY_E, KEY_ENTER]:
		c = main.player.facing_tile()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = main.world.get_local_mouse_position() / float(T)
		c = Vector2i(floori(p.x), floori(p.y))
		if not main._adjacent(c, main.player.tile):
			return false
	else:
		return false
	var slot: Dictionary = _g().SLOTS[_g().sel]
	if has_sprinkler(c):
		main.player.face_toward(c)
		main.hud.show_dialog({"title": "Sprinkler", "text": "It waters the 8 tiles around it every morning.",
			"choices": [
				{"label": "Pick it up", "fn": func():
					pick_up_sprinkler(c)
					main.hud.close_dialog()
					main.hud.toast("You pick up the sprinkler.")},
				{"label": "Leave it", "fn": main.hud.close_dialog, "esc": true}]})
		return true
	if slot["id"] != "hoe" and not _g().field.has(tile_key(c)) and why_not_place(c) == "":
		main.player.face_toward(c)
		main.hud.show_dialog({"title": "Sprinkler", "text": "Set a sprinkler here? Every morning it waters the 8 tilled tiles around it.",
			"choices": [
				{"label": "Place it", "fn": func():
					place_sprinkler(c)
					main.hud.close_dialog()
					main.hud.toast("Sprinkler placed. It'll water the tiles around it every morning.")},
				{"label": "Not now", "fn": main.hud.close_dialog, "esc": true}]})
		return true
	return false


static func use_object(main: Node, obj: Dictionary, _slot: Dictionary) -> bool:
	if obj.get("kind", "") != "forge":
		return false
	forge_menu(main)
	return true


# ---------- the forge menu ----------

static func _carry_text() -> String:
	var g := _g()
	var parts: PackedStringArray = []
	for k in ["copper", "iron", "wood", "copper_bar", "iron_bar", "sprinkler"]:
		if int(g.inv.get(k, 0)) > 0:
			parts.append("%d %s" % [int(g.inv[k]), _name(k).to_lower()])
	return "You carry " + (", ".join(parts) if not parts.is_empty() else "nothing for the forge") + "."


static func forge_menu(main: Node) -> void:
	var hud = main.hud
	if not forge_lit():
		hud.show_dialog({"title": "The old forge", "text": "The hearth has been cold for years. Soot, a dusty anvil, " +
			"and a stack of bellows nobody has pumped in a long time. A forge wants fire and someone stubborn.",
			"choices": [{"label": "Leave", "fn": hud.close_dialog, "esc": true}]})
		return
	var lines: PackedStringArray = ["The forge is lit. " + _carry_text()]
	var tools: PackedStringArray = []
	for id in TOOLS:
		if tool_level(id) > 0:
			tools.append(tool_name(id))
	if not tools.is_empty():
		lines.append("Your gear: " + ", ".join(tools) + ".")
	if not Hooks.unlocked("smelting"):
		lines.append("You don't know how to smelt ore into bars yet.")
	var ch := []
	if Hooks.unlocked("smelting"):
		for bar in BARS:
			var b: Dictionary = BARS[bar]
			var why := why_not_smelt(bar)
			ch.append({"label": "Smelt a %s (%d %s, %d wood)" % [_name(bar).to_lower(), b["ore_n"], _name(b["ore"]).to_lower(), b["wood"]],
				"disabled": why != "", "fn": func():
					smelt(bar, 1)
					hud.toast("The ore runs bright. You pour a %s." % _name(bar).to_lower())
					forge_menu(main)})
	ch.append({"label": "Upgrade gear", "fn": func(): _upgrade_menu(main)})
	if Hooks.unlocked("sprinklers"):
		var why_c := why_not_craft()
		ch.append({"label": "Make a sprinkler (1 copper bar, 1 iron bar)", "disabled": why_c != "", "fn": func():
			craft_sprinkler()
			hud.toast("You make a sprinkler. Set it in the field on your farm.")
			forge_menu(main)})
	if Hooks.unlocked("order_board"):
		ch.append({"label": "Order board (%d open)" % open_orders().size(), "fn": func(): _orders_menu(main)})
	ch.append({"label": "Leave", "fn": hud.close_dialog, "esc": true})
	hud.show_dialog({"title": "The forge", "text": "\n".join(lines), "choices": ch})


static func _upgrade_menu(main: Node) -> void:
	var hud = main.hud
	var ch := []
	var lines: PackedStringArray = [_carry_text() + " You have %dg." % int(_g().gold)]
	for id in TOOLS:
		if not Hooks.unlocked(TOOLS[id]["unlock"]):
			continue
		var c := upgrade_cost(id)
		if c.is_empty():
			ch.append({"label": "%s: the best there is" % tool_name(id), "disabled": true, "fn": func(): pass})
			continue
		var nxt := tool_level(id) + 1
		ch.append({"label": "%s (%s, %dg)" % [tool_name(id, nxt), _plural(c["bar"], c["n"]), c["gold"]],
			"disabled": why_not_upgrade(id) != "", "fn": func():
				upgrade(id)
				hud.toast("Your %s %s." % [tool_name(id).to_lower(), effect_text(id, tool_level(id))])
				_upgrade_menu(main)})
	if ch.is_empty():
		lines.append("You don't know how to upgrade anything yet.")
	ch.append({"label": "Back", "fn": func(): forge_menu(main), "esc": true})
	hud.show_dialog({"title": "Upgrade gear", "text": "\n".join(lines), "choices": ch})


static func _orders_menu(main: Node) -> void:
	var hud = main.hud
	var ch := []
	var lines: PackedStringArray = []
	var orders := open_orders()
	if orders.is_empty():
		lines.append("No orders pinned up today. Check back tomorrow.")
	for i in orders.size():
		var o: Dictionary = orders[i]
		var info := order_info(o)
		var who := Cast.display_name(info["who"])
		lines.append("[b]%s[/b] wants %s: %s by day %d, pays %dg." % [who, info["what"], _plural(info["item"], info["n"]),
			int(o["due"]), order_pay(o)])
		ch.append({"label": "Fill %s's order" % who, "disabled": why_not_fill(i) != "", "fn": func():
			var msg := fill_order(i)
			if msg != "":
				hud.toast(msg)
			_orders_menu(main)})
	lines.append(_carry_text())
	ch.append({"label": "Back", "fn": func(): forge_menu(main), "esc": true})
	hud.show_dialog({"title": "Order board", "text": "\n".join(lines), "choices": ch})


# ---------- debug console ----------

static func debug_help() -> Array:
	return [
		["forge", "light the forge and learn every smithing unlock (not masterwork)"],
		["smelt <copper_bar|iron_bar> [n]", "smelt n bars, adding any ore and wood you lack"],
		["upgrade <axe|pick|hoe|can|weapon>", "free upgrade, one level"],
		["toollevels", "tool and weapon levels and what they do"],
		["sprinkler [n]", "get n sprinklers (1); lists placed ones"],
		["orders [post|fill <i>]", "list the order board, post the next order, or fill one"],
	]


static func debug_command(cmd: String, args: PackedStringArray) -> String:
	var g := _g()
	match cmd:
		"forge":
			for id in ["forge", "smelting", "sprinklers", "order_board"]:
				if not Hooks.unlocked(id):
					Hooks.unlock(id)
			return "The forge is lit; smelting, sprinklers and the order board are unlocked."
		"smelt":
			var bar: String = args[0] if args.size() > 0 else "copper_bar"
			if not bar.ends_with("_bar"):
				bar += "_bar"
			if not BARS.has(bar):
				return "Bars: " + ", ".join(BARS.keys())
			var n: int = int(args[1]) if args.size() > 1 else 1
			for id in ["forge", "smelting"]:
				if not Hooks.unlocked(id):
					Hooks.unlock(id)
			var b: Dictionary = BARS[bar]
			g.inv[b["ore"]] = maxi(int(g.inv[b["ore"]]), int(b["ore_n"]) * n)
			g.inv["wood"] = maxi(int(g.inv["wood"]), int(b["wood"]) * n)
			return "Smelted %s." % _plural(bar, smelt(bar, n))
		"upgrade":
			var id: String = args[0] if args.size() > 0 else ""
			if not TOOLS.has(id):
				return "Tools: " + ", ".join(TOOLS.keys())
			if tool_level(id) >= MAX_LEVEL:
				return "%s is already the best there is." % tool_name(id)
			set_level(id, tool_level(id) + 1)
			return "%s: %s." % [tool_name(id), effect_text(id, tool_level(id))]
		"toollevels":
			var rows: PackedStringArray = []
			for id in TOOLS:
				var lv := tool_level(id)
				rows.append("%-8s %d %-22s %s" % [id, lv, tool_name(id), effect_text(id, lv) if lv > 0 else ""])
			rows.append("can bonus applied: %d (max water %d)" % [water_bonus(), int(g.max_water)])
			return "\n".join(rows)
		"sprinkler":
			var n: int = int(args[0]) if args.size() > 0 else 1
			g.inv["sprinkler"] = int(g.inv.get("sprinkler", 0)) + n
			g.changed.emit()
			return "You have %s. Placed on the farm: %s" % [_plural("sprinkler", int(g.inv["sprinkler"])),
				", ".join(sprinklers()) if not sprinklers().is_empty() else "none"]
		"orders":
			if args.size() > 0 and args[0] == "post":
				var o := post_order()
				if o.is_empty():
					return "No order posted (board full, or everyone is waiting already)."
			elif args.size() > 1 and args[0] == "fill":
				var why := why_not_fill(int(args[1]))
				if why != "":
					return why
				return fill_order(int(args[1]))
			var rows: PackedStringArray = []
			for i in open_orders().size():
				var o: Dictionary = open_orders()[i]
				var info := order_info(o)
				rows.append("%d  %s: %s, due day %d, %dg" % [i, info["who"], _plural(info["item"], info["n"]), int(o["due"]), order_pay(o)])
			return "\n".join(rows) if not rows.is_empty() else "No open orders." + ("" if Hooks.unlocked("order_board") else " (order_board is locked)")
	return ""
