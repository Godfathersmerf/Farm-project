## Debug tools: a command console (` or F1) and a debug room (F9) with stations for every system.
## Only in debug builds (running from the editor, or a debug export). Docs: docs/DEBUG.md.
## The command engine is run(line) -> String, so tests and the room's stations share one code path.
## Debug tools change state directly (Game, Skills, Story); they are not game rules.
class_name DebugTools
extends CanvasLayer

const ROOM := "debug"
const ROOM_SPAWN := Vector2i(12, 8)
## Where `tp` puts you in each area: a walkable tile next to the usual way in.
const ARRIVE := {
	"farm": Vector2i(3, 4), "town": Vector2i(2, 17), "forest": Vector2i(20, 25),
	"cave1": Vector2i(3, 4), "cave2": Vector2i(3, 4), "cave3": Vector2i(3, 4),
	"cave4": Vector2i(3, 4), "cave5": Vector2i(3, 4), "debug": ROOM_SPAWN,
}
const HELP := [
	["help [command]", "this list, or one command"],
	["status", "day, time, gold, energy, area, skills"],
	["room", "go to the debug room, or back (also F9)"],
	["tp <area> [x y]", "go to farm, town, forest, cave1-5, debug"],
	["gold <n>", "add gold (negative takes away)"],
	["give <item|all> [n]", "crops, <crop>_seed, goods, fish ids; 'items' lists them"],
	["items", "list every item id"],
	["energy [n]", "set energy (default: full)"],
	["water", "fill the watering can"],
	["god [on|off]", "energy stays full (monsters can't knock you out)"],
	["xp <skill> <n>", "add XP to farming, exploration, combat or speech"],
	["level <skill|all> <n>", "set a skill's level (1-20); gives the points you'd have earned"],
	["sp <n>", "add skill points (SP) for any tree"],
	["points <skill> <n>", "add points for one tree"],
	["perks [skill]", "list perk ids and ranks"],
	["perk <id|all> [skill]", "learn a perk at max rank, ignoring cost and requirements"],
	["unperk <id|all>", "forget perks (one-off on_learn effects aren't undone)"],
	["friend <villager|all> <n>", "add friendship (0-100); villagers: juniper, mira, bram, wren"],
	["fact <villager> <text>", "add a memory fact the villager will bring up"],
	["rumor <villager> <text>", "start a rumor with a villager"],
	["time <hh[:mm]>", "set the clock, 6 to 25 (25 = 1 AM)"],
	["day <n>", "jump to day n (season follows)"],
	["season <name>", "jump to the first day of spring, summer, fall or winter"],
	["sleep", "end the day now (shipping pays, crops grow)"],
	["rain [on|off]", "set the weather"],
	["beats", "list story beats (* = eligible now)"],
	["beat <id>", "play a story beat now"],
	["flag <name> [on|off]", "set or clear a story flag"],
	["spawn <monster> [n]", "slime, blue_slime, bat, crab, king_slime"],
	["clear", "remove every monster here"],
	["save", "save the game now"],
]

var main: Node2D  # main.gd
var god := false
var _back: Array = []  # [area, tile, facing] to return to from the room
var _panel: PanelContainer
var _log: RichTextLabel
var _line: LineEdit
var _history: PackedStringArray = []
var _hist_i := 0
var _close_after := false


static func enabled() -> bool:
	return OS.is_debug_build()


func _ready() -> void:
	layer = 50
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.92)
	sb.border_color = Color("#ffcf5a")
	sb.border_width_bottom = 2
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.position = Vector2.ZERO
	_panel.size = Vector2(960, 330)
	_panel.visible = false
	add_child(_panel)
	var box := VBoxContainer.new()
	_panel.add_child(box)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(940, 270)
	_log.add_theme_font_size_override("normal_font_size", 15)
	_log.add_theme_font_size_override("bold_font_size", 15)
	box.add_child(_log)
	_line = LineEdit.new()
	_line.placeholder_text = "Type a command (help), Enter to run, Esc or ` to close"
	_line.add_theme_font_size_override("font_size", 16)
	_line.text_submitted.connect(_on_submit)
	_line.gui_input.connect(_on_input_key)
	box.add_child(_line)
	_print("[b]Debug console[/b]. Type [b]help[/b]. F9 goes to the debug room.")


func _process(_delta: float) -> void:
	if god and Game.energy < Game.max_energy:
		Game.energy = Game.max_energy
		Game.changed.emit()


## Keys that work anywhere: ` or F1 opens the console, F9 goes to the room and back.
## Runs before the GUI, so the console's own text box can't swallow the toggle key.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k: int = event.physical_keycode
	if k == KEY_QUOTELEFT or k == KEY_F1:
		toggle_console()
		get_viewport().set_input_as_handled()
	elif k == KEY_F9 and not is_open():
		_print(room())
		main.hud.toast("Debug room" if main.world.area == ROOM else Areas.NAMES[main.world.area])
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _panel.visible


func toggle_console() -> void:
	if _panel.visible:
		_panel.visible = false
		_line.release_focus()
		Game.paused = main.hud.is_open()
	else:
		_panel.visible = true
		_line.grab_focus()
		Game.paused = true


func _on_input_key(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			toggle_console()
			_line.accept_event()
		KEY_UP:
			if not _history.is_empty():
				_hist_i = maxi(0, _hist_i - 1)
				_line.text = _history[_hist_i]
				_line.caret_column = _line.text.length()
			_line.accept_event()
		KEY_DOWN:
			_hist_i = mini(_history.size(), _hist_i + 1)
			_line.text = _history[_hist_i] if _hist_i < _history.size() else ""
			_line.caret_column = _line.text.length()
			_line.accept_event()


func _on_submit(text: String) -> void:
	_line.clear()
	if text.strip_edges() == "":
		return
	_history.append(text)
	_hist_i = _history.size()
	_print("[color=#ffcf5a]> %s[/color]" % text)
	var out := run(text)
	if out != "":
		_print(out)
	if _close_after:
		_close_after = false
		toggle_console()


func _print(t: String) -> void:
	_log.append_text(t + "\n")


# ---------- the command engine ----------

## Run one command line. Returns what to show (plain text; the console adds colour).
func run(line: String) -> String:
	var a := line.strip_edges().split(" ", false)
	if a.is_empty():
		return ""
	_close_after = false  # set again below by commands that close the console (sleep, beat)
	var cmd := a[0].to_lower()
	var args := a.slice(1)
	match cmd:
		"help", "?": return _help(args)
		"status": return status()
		"room": return room()
		"tp": return _tp(args)
		"gold": return _gold(args)
		"give": return _give(args)
		"items": return "Items: " + ", ".join(all_items())
		"energy": return _energy(args)
		"water":
			Game.water = Game.max_water
			Game.changed.emit()
			return "Watering can full (%d)." % Game.water
		"god":
			god = _on_off(args, not god)
			return "God mode %s." % ("on" if god else "off")
		"xp": return _xp(args)
		"level", "lvl": return _level(args)
		"sp": return _sp(args)
		"points": return _points(args)
		"perks": return _perks(args)
		"perk": return _perk(args)
		"unperk": return _unperk(args)
		"friend": return _friend(args)
		"fact": return _fact(args)
		"rumor": return _rumor(args)
		"time": return _time(args)
		"day": return _day(args)
		"season": return _season(args)
		"sleep":
			_close_after = true
			main.hud.close_dialog()
			Game.end_day(false)
			return "Slept."
		"rain": return _rain(args)
		"beats": return _beats()
		"beat": return _beat(args)
		"flag": return _flag(args)
		"spawn": return _spawn(args)
		"clear":
			var n: int = main.monsters.list.size()
			main.monsters.clear()
			return "Removed %d monster%s." % [n, "" if n == 1 else "s"]
		"save":
			Game.save_game()
			return "Saved."
	for r in Hooks.call_all("debug_command", [cmd, args]):  # feature systems add commands (hooks.gd)
		if String(r) != "":
			return String(r)
	return "Unknown command '%s'. Type help." % cmd


func _help(args: PackedStringArray) -> String:
	var rows: PackedStringArray = []
	var all := HELP.duplicate()
	for extra in Hooks.call_all("debug_help"):  # each system returns [[usage, what], ...]
		all.append_array(extra)
	for h in all:
		if args.is_empty() or String(h[0]).begins_with(args[0]):
			rows.append("%-28s %s" % [h[0], h[1]])
	return "\n".join(rows) if not rows.is_empty() else "No command '%s'." % args[0]


func status() -> String:
	var lv: PackedStringArray = []
	for k in Skills.SKILLS:
		lv.append("%s %d (%d pts)" % [Skills.NAMES[k], Skills.skill_level(k), int(Skills.st()["points"][k])])
	return "Day %d, %s, %s, %s. Gold %d. Energy %d/%d. Water %d/%d.\nArea %s at %s. Level %d, SP %d. God %s.\n%s" % [
		Game.day, Game.fmt_time(), Game.season_name(), Game.weather_word(), Game.gold, Game.energy, Game.max_energy,
		Game.water, Game.max_water, main.world.area, main.player.tile, int(Skills.st()["level"]), int(Skills.st()["sp"]),
		"on" if god else "off", ", ".join(lv)]


## To the debug room, or back to where you came from.
func room() -> String:
	if main.world.area == ROOM:
		var b: Array = _back if not _back.is_empty() else ["farm", ARRIVE["farm"], "down"]
		_back = []
		_go(b[0], b[1], b[2])
		return "Back to %s." % Areas.NAMES[b[0]]
	_back = [main.world.area, main.player.tile, main.player.dir]
	_go(ROOM, ROOM_SPAWN)
	return "In the debug room. Walk up to a station and press E. F9 to go back."


## Change area. Trips into or out of the room aren't real travel: Exploration XP, player XP
## and the "places seen" list are put back as they were, so they don't count.
func _go(area: String, at: Vector2i, facing := "down") -> void:
	if area != ROOM and main.world.area != ROOM:
		main.go_to_area(area, at, facing)
		return
	var s := Skills.st()
	var sk: Dictionary = s["skills"]["exploration"]
	var d := Skills.data("exploration")
	var keep := [s["xp"], s["level"], s["sp"], s["points"]["exploration"], sk["xp"], sk["level"], s["news"].size(),
		d.get("seen_areas", ["farm"]).duplicate()]
	main.go_to_area(area, at, facing)
	s["xp"] = keep[0]
	s["level"] = keep[1]
	s["sp"] = keep[2]
	s["points"]["exploration"] = keep[3]
	sk["xp"] = keep[4]
	sk["level"] = keep[5]
	s["news"].resize(keep[6])
	d["seen_areas"] = keep[7]
	Game.changed.emit()


func _tp(args: PackedStringArray) -> String:
	if args.is_empty() or not Areas.MAPS.has(args[0]):
		return "Areas: " + ", ".join(Areas.MAPS.keys())
	var at: Vector2i = ARRIVE.get(args[0], Vector2i(2, 2))
	if args.size() >= 3:
		at = Vector2i(int(args[1]), int(args[2]))
		var sz := Areas.size_of(args[0])
		if at.x < 0 or at.y < 0 or at.x >= sz.x or at.y >= sz.y:
			return "%s is off the %s map (0-%d, 0-%d)." % [at, args[0], sz.x - 1, sz.y - 1]
		if main.world.SOLID.contains(main.world.tile_in(args[0], at)) or not Areas.exit_at(args[0], at).is_empty():
			return "Can't stand on %s in %s (wall, water, object or exit)." % [at, args[0]]
	if args[0] != ROOM and main.world.area == ROOM:
		_back = []
	elif args[0] == ROOM and main.world.area != ROOM:
		_back = [main.world.area, main.player.tile, main.player.dir]
	_go(args[0], at)
	return "Went to %s at %s." % [args[0], at]


func _gold(args: PackedStringArray) -> String:
	var n := int(args[0]) if not args.is_empty() else 1000
	Game.gold = maxi(0, Game.gold + n)
	Game.changed.emit()
	return "Gold: %d." % Game.gold


## Every id `give` accepts: crops, their seeds, goods (wood, ore, finds), fish.
static func all_items() -> PackedStringArray:
	var out: PackedStringArray = []
	for c in Game.CROPS:
		out.append(c)
		out.append(c + "_seed")
	for g in Game.GOODS:
		out.append(g)
	for f in Fishing.FISH:
		out.append(f)
	return out


func _give(args: PackedStringArray) -> String:
	if args.is_empty():
		return "give <item|all> [n]. Type items for the list."
	var n := int(args[1]) if args.size() > 1 else 10
	var ids: PackedStringArray = all_items() if args[0] == "all" else PackedStringArray([args[0]])
	for id in ids:
		if Fishing.FISH.has(id):
			Game.fishing["bag"][id] = maxi(0, int(Game.fishing["bag"].get(id, 0)) + n)
		elif all_items().has(id):
			Game.inv[id] = maxi(0, int(Game.inv.get(id, 0)) + n)
		else:
			return "No item '%s'. Type items for the list." % id
	Game.rebuild_slots()
	Game.changed.emit()
	return "Gave %d of %s." % [n, "everything" if args[0] == "all" else args[0]]


func _energy(args: PackedStringArray) -> String:
	Game.energy = clampi(int(args[0]) if not args.is_empty() else Game.max_energy, 0, Game.max_energy)
	Game.changed.emit()
	return "Energy %d/%d." % [Game.energy, Game.max_energy]


func _skill_arg(s: String) -> String:
	for k in Skills.SKILLS:
		if k.begins_with(s.to_lower()):
			return k
	return ""


func _xp(args: PackedStringArray) -> String:
	if args.size() < 2 or _skill_arg(args[0]) == "":
		return "xp <skill> <n>. Skills: " + ", ".join(Skills.SKILLS)
	var k := _skill_arg(args[0])
	Skills.add_xp(k, int(args[1]), "debug")
	return "%s is level %d." % [Skills.NAMES[k], Skills.skill_level(k)]


## Set a skill to a level. Raising it gives the tree points those levels would have earned.
func set_level(k: String, n: int) -> void:
	var s := Skills.st()
	var sk: Dictionary = s["skills"][k]
	n = clampi(n, 1, Skills.MAX_SKILL)
	var gained := n - int(sk["level"])
	sk["level"] = n
	sk["xp"] = 0
	if gained > 0:
		s["points"][k] = int(s["points"][k]) + gained
	Game.changed.emit()


func _level(args: PackedStringArray) -> String:
	if args.size() < 2:
		return "level <skill|all> <n>"
	var ks: Array = Skills.SKILLS if args[0] == "all" else [_skill_arg(args[0])]
	if ks[0] == "":
		return "No skill '%s'. Skills: %s" % [args[0], ", ".join(Skills.SKILLS)]
	for k in ks:
		set_level(k, int(args[1]))
	return "Set %s to level %d." % ["every skill" if args[0] == "all" else Skills.NAMES[ks[0]], clampi(int(args[1]), 1, Skills.MAX_SKILL)]


func _sp(args: PackedStringArray) -> String:
	var s := Skills.st()
	s["sp"] = maxi(0, int(s["sp"]) + (int(args[0]) if not args.is_empty() else 10))
	Game.changed.emit()
	return "SP: %d." % int(s["sp"])


func _points(args: PackedStringArray) -> String:
	if args.size() < 2 or _skill_arg(args[0]) == "":
		return "points <skill> <n>"
	var k := _skill_arg(args[0])
	Skills.st()["points"][k] = maxi(0, int(Skills.st()["points"][k]) + int(args[1]))
	Game.changed.emit()
	return "%s points: %d." % [Skills.NAMES[k], int(Skills.st()["points"][k])]


func _perks(args: PackedStringArray) -> String:
	var ks: Array = Skills.SKILLS if args.is_empty() else [_skill_arg(args[0])]
	var rows: PackedStringArray = []
	for k in ks:
		if k == "":
			return "No skill '%s'." % args[0]
		for p in Skills.tree(k):
			var id: String = p["id"]
			rows.append("%-26s %-20s %d/%d" % [id, p["name"], Skills.rank(id), int(p["ranks"])])
	return "\n".join(rows)


## Learn a perk at its max rank, skipping cost, level and requirements. Runs on_learn for each rank.
func force_learn(id: String) -> bool:
	var p := Skills.perk(id)
	if p.is_empty():
		return false
	var script = load(Skills.TREE_FILES[p["skill"]])
	while Skills.rank(id) < int(p["ranks"]):
		Skills.st()["perks"][id] = Skills.rank(id) + 1
		Skills.apply_stats()
		if script != null and script.has_method("on_learn"):
			script.on_learn(id, Skills.rank(id))
	Game.changed.emit()
	return true


func _perk(args: PackedStringArray) -> String:
	if args.is_empty():
		return "perk <id|all> [skill]. Type perks for ids."
	if args[0] == "all":
		var ks: Array = Skills.SKILLS if args.size() < 2 else [_skill_arg(args[1])]
		if ks[0] == "":
			return "No skill '%s'. Skills: %s" % [args[1], ", ".join(Skills.SKILLS)]
		var n := 0
		for k in ks:
			for p in Skills.tree(k):
				force_learn(p["id"])
				n += 1
		return "Learned %d perks." % n
	return "Learned %s." % Skills.perk(args[0])["name"] if force_learn(args[0]) else "No perk '%s'. Type perks." % args[0]


func _unperk(args: PackedStringArray) -> String:
	if args.is_empty():
		return "unperk <id|all>"
	var pk: Dictionary = Skills.st()["perks"]
	if args[0] == "all":
		pk.clear()
	elif pk.has(args[0]):
		pk.erase(args[0])
	else:
		return "You don't have '%s'." % args[0]
	Skills.apply_stats()
	Game.changed.emit()
	return "Forgot %s. (One-off effects from learning stay.)" % ("every perk" if args[0] == "all" else args[0])


static func villagers() -> Array:
	var out: Array = ["juniper"]
	out.append_array(Cast.ids())
	return out


func _friend(args: PackedStringArray) -> String:
	if args.is_empty():
		return "friend <villager|all> <n>. Villagers: " + ", ".join(villagers())
	var ids: Array = villagers() if args[0] == "all" else [args[0]]
	var n := int(args[1]) if args.size() > 1 else 20
	var rows: PackedStringArray = []
	for id in ids:
		if not villagers().has(id):
			return "No villager '%s'. Villagers: %s" % [id, ", ".join(villagers())]
		Game.befriend_id(id, n)
		rows.append("%s %d" % [Cast.display_name(id), Game.memory_of(id).friendship])
	return "Friendship: " + ", ".join(rows)


func _fact(args: PackedStringArray) -> String:
	if args.size() < 2 or not villagers().has(args[0]):
		return "fact <villager> <text>"
	Game.remember_for(args[0], " ".join(args.slice(1)), "debug")
	return "%s remembers it." % Cast.display_name(args[0])


func _rumor(args: PackedStringArray) -> String:
	if args.size() < 2 or not villagers().has(args[0]):
		return "rumor <villager> <text>"
	var id := Gossip.start(args[0], " ".join(args.slice(1)))
	return "Rumor %d started with %s. It spreads when villagers meet." % [id, Cast.display_name(args[0])]


func _time(args: PackedStringArray) -> String:
	if args.is_empty():
		return "time <hh[:mm]>, 6 to 25. Now %s." % Game.fmt_time()
	var hm := args[0].split(":")
	var m := int(hm[0]) * 60 + (int(hm[1]) if hm.size() > 1 else 0)
	Game.minute = clampi(m, 6 * 60, Game.PASS_OUT_MINUTE - 10)
	Game.changed.emit()
	return "Time: %s." % Game.fmt_time()


func _day(args: PackedStringArray) -> String:
	if args.is_empty():
		return "day <n>. Today is day %d." % Game.day
	Game.day = maxi(1, int(args[0]))
	Game.rebuild_slots()
	Game.changed.emit()
	return "Day %d, %s." % [Game.day, Game.season_name()]


func _season(args: PackedStringArray) -> String:
	if args.is_empty() or not Game.SEASONS.has(args[0]):
		return "season <%s>" % "|".join(Game.SEASONS)
	var year := (Game.day - 1) / (Game.DAYS_PER_SEASON * Game.SEASONS.size())
	return _day(PackedStringArray([str(1 + year * Game.DAYS_PER_SEASON * 4 + Game.SEASONS.find(args[0]) * Game.DAYS_PER_SEASON)]))


func _rain(args: PackedStringArray) -> String:
	Game.rain = _on_off(args, not Game.rain)
	Game.changed.emit()
	return "Weather: %s." % Game.weather_word()


func _beats() -> String:
	var ok := {}
	for b in Story.eligible_beats():
		ok[b["id"]] = true
	var rows: PackedStringArray = []
	for b in Story.beats:
		rows.append("%s %-20s %s" % ["*" if ok.has(b["id"]) else " ", b["id"], b["title"]])
	return "\n".join(rows)


func _beat(args: PackedStringArray) -> String:
	if args.is_empty():
		return "beat <id>. Type beats for the list."
	var b: Dictionary = Story.get_beat(args[0])
	if b.is_empty():
		return "No beat '%s'. Type beats." % args[0]
	_close_after = true
	main.hud.close_dialog()
	main._show_beat(b, Story.fill(String(b["text"])))
	return "Playing %s." % b["title"]


func _flag(args: PackedStringArray) -> String:
	if args.is_empty():
		return "Flags: " + (", ".join(PackedStringArray(Story.flags.keys())) if not Story.flags.is_empty() else "none")
	if _on_off(args.slice(1), true):
		Story.flags[args[0]] = true
	else:
		Story.flags.erase(args[0])
	return "Flag %s %s." % [args[0], "on" if Story.flags.has(args[0]) else "off"]


func _spawn(args: PackedStringArray) -> String:
	if args.is_empty() or not Monsters.KINDS.has(args[0]):
		return "spawn <%s> [n]" % "|".join(Monsters.KINDS.keys())
	var made := 0
	for i in clampi(int(args[1]) if args.size() > 1 else 1, 1, 20):
		if not main.monsters.spawn(args[0]).is_empty():
			made += 1
	return "Spawned %d %s." % [made, Monsters.KINDS[args[0]]["name"]] if made > 0 else "No room to spawn here."


static func _on_off(args: PackedStringArray, default: bool) -> bool:
	if args.is_empty():
		return default
	return ["on", "1", "true", "yes"].has(args[0].to_lower())


# ---------- the room's stations ----------

## Using a station in the debug room (objects with "use": "debug" in areas.gd).
func use_station(obj: Dictionary) -> void:
	match obj.get("station", ""):
		"skills": _skills_menu()
		"perks": _menu("Perk well", "Learn or forget perks. Learning here skips cost and requirements.",
			[["Learn all perks", "perk all"], ["Forget all perks", "unperk all"], ["+10 SP", "sp 10"],
			["Open the skill trees (K)", "@skills"]])
		"items": _menu("Supply crates", "Take what you need.",
			[["10 of everything", "give all 10"], ["+1,000 gold", "gold 1000"], ["+10,000 gold", "gold 10000"],
			["Wood x50", "give wood 50"], ["Ore and finds x20", "@ores"], ["Every fish x5", "@fish"],
			["Every seed x20", "@seeds"]])
		"time": _menu("Clock lamp", "It's %s, %s, day %d (%s)." % [Game.fmt_time(), Game.season_name(), Game.day, Game.weather_word()],
			[["6 AM", "time 6"], ["Noon", "time 12"], ["6 PM", "time 18"], ["Toggle rain", "rain"],
			["Sleep (next day)", "sleep"], ["Spring", "season spring"], ["Summer", "season summer"],
			["Fall", "season fall"], ["Winter", "season winter"]], false, func(): use_station(obj))
		"people": _people_menu()
		"story": _story_menu(0)
		"monsters": _menu("Monster barrel", "Something rattles inside. Spawns near you, in this room.",
			[["Slime", "spawn slime"], ["Blue slime", "spawn blue_slime"], ["Cave bat", "spawn bat"],
			["Rock crab", "spawn crab"], ["Slime King", "spawn king_slime"], ["5 slimes", "spawn slime 5"],
			["Clear all", "clear"], ["God mode on/off", "god"]])
		"rest": _menu("Rest flowers", "They smell like a nap.",
			[["Full energy", "energy"], ["Fill the can", "water"], ["God mode on/off", "god"], ["Save now", "save"]])
		"travel": _menu("Travel sign", "Where to?",
			[["Farm", "tp farm"], ["Town", "tp town"], ["Forest", "tp forest"], ["Mine 1", "tp cave1"],
			["Mine 2", "tp cave2"], ["Mine 3", "tp cave3"], ["Mine 4", "tp cave4"], ["Mine 5 (boss)", "tp cave5"],
			["Back where I was", "room"]], true)
		_:
			main.hud.toast(obj.get("label", ""))


## A dialog whose buttons run commands. It reopens after each one, so you can click again.
## A command starting with @ is a shortcut handled here. leave: close after running (travel).
## reopen: rebuilds the menu after a button (for menus that show numbers); default reopens it as is.
func _menu(title: String, text: String, items: Array, leave := false, reopen := Callable()) -> void:
	var ch := []
	for it in items:
		var cmd: String = it[1]
		ch.append({"label": it[0], "fn": func():
			var out := _shortcut(cmd)
			if _close_after or leave:
				_close_after = false
				if main.hud.choice_count() > 0 and main.hud._dlg_title.text == title:
					main.hud.close_dialog()
				if out != "":
					main.hud.toast(out)
				return
			main.hud.toast(out)
			if reopen.is_valid():
				reopen.call()
			else:
				_menu(title, text, items, leave)})
	ch.append({"label": "Close", "fn": main.hud.close_dialog, "esc": true})
	main.hud.show_dialog({"title": title, "text": text, "choices": ch})


func _shortcut(cmd: String) -> String:
	match cmd:
		"@skills":
			main.hud.close_dialog()
			main.hud.toggle_skills()
			_close_after = true  # leave the skills screen showing; don't reopen the menu over it
			return ""
		"@ores":
			for g in Mine.ITEMS:
				run("give %s 20" % g)
			return "Gave 20 of every ore and find."
		"@fish":
			for f in Fishing.FISH:
				run("give %s 5" % f)
			return "Gave 5 of every fish."
		"@seeds":
			for c in Game.CROPS:
				run("give %s_seed 20" % c)
			return "Gave 20 of every seed."
	return run(cmd)


func _skills_menu() -> void:
	var ch := []
	for k in Skills.SKILLS:
		var key: String = k
		ch.append({"label": "%s %d" % [Skills.NAMES[k], Skills.skill_level(k)], "fn": func(): _one_skill_menu(key)})
	ch.append({"label": "All skills to 10", "fn": func():
		main.hud.toast(run("level all 10"))
		_skills_menu()})
	ch.append({"label": "All skills to 20", "fn": func():
		main.hud.toast(run("level all 20"))
		_skills_menu()})
	ch.append({"label": "Close", "fn": main.hud.close_dialog, "esc": true})
	main.hud.show_dialog({"title": "Skill fountain", "text": "Pick a skill. Levels give tree points, as if earned.\n%s" % status().split("\n")[2], "choices": ch})


func _one_skill_menu(k: String) -> void:
	var lv := Skills.skill_level(k)
	_menu("%s (level %d, %d points)" % [Skills.NAMES[k], lv, int(Skills.st()["points"][k])],
		"Set the level, add XP, or learn this tree's perks.",
		[["+1 level", "level %s %d" % [k, lv + 1]], ["Level 5", "level %s 5" % k], ["Level 10", "level %s 10" % k],
		["Level 20", "level %s 20" % k], ["Back to 1", "level %s 1" % k], ["+50 XP", "xp %s 50" % k],
		["+5 points", "points %s 5" % k], ["Learn this tree", "perk all %s" % k]], false, func(): _one_skill_menu(k))


func _people_menu() -> void:
	var items := [["Everyone +20", "friend all 20"], ["Everyone to max", "friend all 100"], ["Everyone -20", "friend all -20"]]
	for id in villagers():
		items.append(["%s +20 (%d)" % [Cast.display_name(id), Game.memory_of(id).friendship], "friend %s 20" % id])
	_menu("Friendship bench", "Change how villagers feel about you (0-100).", items, false, _people_menu)


func _story_menu(page: int) -> void:
	const PER := 7
	var ok := {}
	for b in Story.eligible_beats():
		ok[b["id"]] = true
	var ch := []
	var all: Array = Story.beats
	for i in range(page * PER, mini(all.size(), (page + 1) * PER)):
		var b: Dictionary = all[i]
		var id: String = b["id"]
		ch.append({"label": ("* " if ok.has(id) else "") + String(b["title"]), "fn": func(): main.hud.toast(_beat(PackedStringArray([id])))})
	if (page + 1) * PER < all.size():
		ch.append({"label": "More", "fn": func(): _story_menu(page + 1)})
	elif page > 0:
		ch.append({"label": "First page", "fn": func(): _story_menu(0)})
	ch.append({"label": "Close", "fn": main.hud.close_dialog, "esc": true})
	main.hud.show_dialog({"title": "Story board", "text": "Play any story beat now. * = its conditions are met today.", "choices": ch})
