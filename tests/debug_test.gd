## Debug console and debug room (debug_tools.gd): every console command's real effect, bad arguments,
## the room trip (no Exploration XP), every station's dialog and buttons, and the room's map.
##   godot --headless --path . -s tests/debug_test.gd
extends SceneTree

var fails := 0
var game
var main
var dbg
var A
var S


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = root.get_node("Game")
	A = load("res://scripts/areas.gd")
	S = load("res://scripts/skills.gd")
	game.delete_save()
	game.new_game()
	game.rain = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	dbg = main.debug
	check(dbg != null, "debug build: main has the debug tools")
	if dbg == null:
		_finish()
		return
	main.hud.close_dialog()

	_test_map()
	_test_basic_commands()
	await _test_god()
	_test_skills_commands()
	_test_people_commands()
	_test_time_commands()
	await _test_story_commands()
	await _test_travel_and_room()
	_test_monster_commands()
	_test_save_and_misc()
	_test_bad_args()
	await _test_stations()
	_finish()


func _finish() -> void:
	if game:
		game.delete_save()
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit()


# ---------- the room's map ----------

func _footprint(o: Array) -> Array:
	var k: Dictionary = A.KINDS[o[0]]
	var out := []
	for y in k["fh"]:
		for x in k["fw"]:
			out.append(Vector2i(o[1] + x, o[2] + y))
	return out


func _test_map() -> void:
	var D = load("res://scripts/debug_tools.gd")
	var W = load("res://scripts/world.gd")
	var room: String = D.ROOM
	var spawn: Vector2i = D.ROOM_SPAWN
	var objs: Array = A.OBJECTS[room]
	var size: Vector2i = A.size_of(room)
	for row in A.MAPS[room]:
		if String(row).length() != size.x:
			check(false, "debug room map rows are all the same width")
	# No two objects share a tile (whole footprint, not just the solid part), none on a wall or water.
	var owner := {}
	var overlap := []
	var bad_ground := []
	for o in objs:
		for c in _footprint(o):
			if owner.has(c):
				overlap.append("%s/%s at %s" % [owner[c], o[0], c])
			owner[c] = o[0]
			if not ".qpd".contains(A.ground(room, c)):
				bad_ground.append("%s at %s on '%s'" % [o[0], c, A.ground(room, c)])
	check(overlap.is_empty(), "debug room: no objects overlap %s" % [overlap])
	check(bad_ground.is_empty(), "debug room: objects stand on open floor, inside the walls %s" % [bad_ground])
	check(not W.SOLID.contains(A.tile(room, spawn)), "ROOM_SPAWN %s is open floor" % spawn)
	# Every station (and the other props) can be reached on foot from the spawn.
	var seen := {spawn: true}
	var q := [spawn]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if seen.has(n) or W.SOLID.contains(A.tile(room, n)):
				continue
			seen[n] = true
			q.append(n)
	var stations := 0
	for o in objs:
		var ok := false
		for c in _footprint(o):
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if seen.has(c + d):
					ok = true
		if A.KINDS[o[0]].get("use", "") == "debug":
			stations += 1
		check(ok, "debug room: %s at %d,%d is reachable on foot from the spawn" % [o[0], o[1], o[2]])
	check(stations >= 9, "debug room has a station for every system (%d)" % stations)
	# Every `tp` arrival tile is open floor.
	for area in D.ARRIVE:
		var at: Vector2i = D.ARRIVE[area]
		check(A.MAPS.has(area) and not W.SOLID.contains(A.tile(area, at)) and A.exit_at(area, at).is_empty(),
			"tp arrival tile for %s %s is open floor" % [area, at])


# ---------- items, gold, energy ----------

func _test_basic_commands() -> void:
	var g0: int = game.gold
	check(dbg.run("gold 500") != "" and game.gold == g0 + 500, "gold 500 adds 500 gold")
	dbg.run("gold -100000")
	check(game.gold == 0, "gold can't go below 0")
	dbg.run("gold")
	check(game.gold == 1000, "gold with no number adds 1000")

	var crop: String = game.CROPS.keys()[0]
	var i0: int = int(game.inv.get(crop, 0))
	dbg.run("give %s 3" % crop)
	check(int(game.inv.get(crop, 0)) == i0 + 3, "give %s 3 adds 3 to the inventory" % crop)
	var s0: int = int(game.inv.get(crop + "_seed", 0))
	dbg.run("give %s_seed" % crop)
	check(int(game.inv.get(crop + "_seed", 0)) == s0 + 10, "give <seed> with no count adds 10")
	dbg.run("give wood 50")
	check(int(game.inv.get("wood", 0)) >= 50, "give wood 50")
	var F = load("res://scripts/fishing.gd")
	var fish: String = F.FISH.keys()[0]
	var f0: int = int(game.fishing["bag"].get(fish, 0))
	dbg.run("give %s 4" % fish)
	check(int(game.fishing["bag"].get(fish, 0)) == f0 + 4, "give <fish> goes to the fish bag, not the inventory")
	check(not game.inv.has(fish), "fish don't land in Game.inv")
	var before := {}
	for id in dbg.all_items():
		before[id] = int(game.fishing["bag"].get(id, 0)) if F.FISH.has(id) else int(game.inv.get(id, 0))
	dbg.run("give all 2")
	var all_ok := true
	for id in dbg.all_items():
		var now: int = int(game.fishing["bag"].get(id, 0)) if F.FISH.has(id) else int(game.inv.get(id, 0))
		if now != before[id] + 2:
			all_ok = false
			print("   give all: %s %d -> %d" % [id, before[id], now])
	check(all_ok, "give all 2 adds 2 of every item id (%d ids)" % dbg.all_items().size())
	dbg.run("give %s -1000" % crop)
	check(int(game.inv.get(crop, 0)) >= 0, "give with a negative count doesn't make a negative stack")
	check(dbg.run("items").contains(crop + "_seed") and dbg.run("items").contains(fish), "items lists crops, seeds and fish")

	dbg.run("energy 30")
	check(game.energy == 30, "energy 30 sets energy")
	dbg.run("energy")
	check(game.energy == game.max_energy, "energy with no number fills it")
	dbg.run("energy 99999")
	check(game.energy == game.max_energy, "energy clamps to the max")
	dbg.run("energy -5")
	check(game.energy == 0, "energy clamps to 0")
	game.water = 0
	dbg.run("water")
	check(game.water == game.max_water, "water fills the can")


func _test_god() -> void:
	dbg.run("god on")
	check(dbg.god, "god on")
	game.energy = 5
	await process_frame
	await process_frame
	check(game.energy == game.max_energy, "god mode refills energy after a frame")
	dbg.run("god off")
	check(not dbg.god, "god off")
	game.energy = 5
	await process_frame
	check(game.energy == 5, "with god mode off, energy stays down")
	dbg.run("god")
	check(dbg.god, "god with no argument toggles it on")
	dbg.run("god")
	check(not dbg.god, "... and off")
	dbg.run("energy")


# ---------- skills ----------

func _total_xp(k: String) -> int:
	var sk: Dictionary = game.skills["skills"][k]
	var t := int(sk["xp"])
	for l in range(1, int(sk["level"])):
		t += S.skill_need(l)
	return t


func _test_skills_commands() -> void:
	var t0 := _total_xp("farming")
	dbg.run("xp farming 50")
	check(_total_xp("farming") == t0 + 50, "xp farming 50 adds 50 farming XP")
	var p0 := int(game.skills["points"]["combat"])
	dbg.run("xp comb 5")
	check(_total_xp("combat") == 5, "xp accepts a skill prefix (comb -> combat)")

	var lv0: int = S.skill_level("speech")
	var sp0 := int(game.skills["points"]["speech"])
	dbg.run("level speech 6")
	check(S.skill_level("speech") == 6, "level speech 6")
	check(int(game.skills["points"]["speech"]) == sp0 + (6 - lv0), "level gives one speech point per level gained")
	dbg.run("level speech 3")
	check(S.skill_level("speech") == 3 and int(game.skills["points"]["speech"]) == sp0 + (6 - lv0),
		"lowering a level takes no points")
	dbg.run("level speech 99")
	check(S.skill_level("speech") == S.MAX_SKILL, "level clamps to %d" % S.MAX_SKILL)
	dbg.run("level speech 0")
	check(S.skill_level("speech") == 1, "level clamps to 1")
	var pts := {}
	var lvs := {}
	for k in S.SKILLS:
		pts[k] = int(game.skills["points"][k])
		lvs[k] = S.skill_level(k)
	dbg.run("level all 10")
	var all_ok := true
	for k in S.SKILLS:
		if S.skill_level(k) != 10 or int(game.skills["points"][k]) != pts[k] + maxi(0, 10 - lvs[k]):
			all_ok = false
	check(all_ok, "level all 10: every skill at 10, points equal to levels gained")

	var spv := int(game.skills["sp"])
	dbg.run("sp 5")
	check(int(game.skills["sp"]) == spv + 5, "sp 5 adds 5 SP")
	dbg.run("sp -100000")
	check(int(game.skills["sp"]) == 0, "sp can't go below 0")
	p0 = int(game.skills["points"]["combat"])
	dbg.run("points combat 3")
	check(int(game.skills["points"]["combat"]) == p0 + 3, "points combat 3")

	var listing: String = dbg.run("perks farming")
	var farm_ids: Array = S.tree("farming").map(func(p): return p["id"])
	check(not farm_ids.is_empty() and listing.contains(farm_ids[0]), "perks farming lists farming perk ids")
	var ex_ids: Array = S.tree("exploration").map(func(p): return p["id"])
	check(not listing.contains(ex_ids[0]), "perks farming doesn't list other trees")
	check(dbg.run("perks").contains(ex_ids[0]), "perks lists every tree")

	# A max_energy perk: ranks at max, Skills.apply_stats raises Game.max_energy.
	var energy_perk := ""
	for p in S.perks().values():
		if p["effects"].has("max_energy"):
			energy_perk = p["id"]
			break
	check(energy_perk != "", "there is a max_energy perk to test with")
	var me0: int = game.max_energy
	dbg.run("perk " + energy_perk)
	var ep: Dictionary = S.perk(energy_perk)
	check(S.rank(energy_perk) == int(ep["ranks"]), "perk %s: learned at max rank" % energy_perk)
	var want := int(float(ep["effects"]["max_energy"]) * int(ep["ranks"]))
	check(game.max_energy == me0 + want, "perk %s: max energy %d -> %d (+%d)" % [energy_perk, me0, game.max_energy, want])
	dbg.run("unperk " + energy_perk)
	check(S.rank(energy_perk) == 0 and game.max_energy == me0, "unperk %s: forgotten, max energy back to %d" % [energy_perk, me0])

	dbg.run("perk all farming")
	var tree_ok := true
	for p in S.tree("farming"):
		if S.rank(p["id"]) != int(p["ranks"]):
			tree_ok = false
	var others_none := true
	for p in S.tree("combat"):
		if S.rank(p["id"]) != 0:
			others_none = false
	check(tree_ok, "perk all farming: every farming perk at max rank")
	check(others_none, "perk all farming leaves other trees alone")
	dbg.run("perk all")
	var every_ok := true
	for p in S.perks().values():
		if S.rank(p["id"]) != int(p["ranks"]):
			every_ok = false
	check(every_ok, "perk all: every perk in every tree at max rank")
	check(game.max_energy > me0, "perk all applies max_energy perks (%d -> %d)" % [me0, game.max_energy])
	dbg.run("unperk all")
	check(game.skills["perks"].is_empty() and game.max_energy == me0, "unperk all: no perks, max energy back to %d" % me0)


# ---------- villagers ----------

func _test_people_commands() -> void:
	var f0: int = game.memory_of("mira").friendship
	dbg.run("friend mira 10")
	check(game.memory_of("mira").friendship == mini(100, f0 + 10), "friend mira 10")
	dbg.run("friend all 500")
	var ok := true
	for id in dbg.villagers():
		if game.memory_of(id).friendship != 100:
			ok = false
	check(ok and dbg.villagers().has("juniper"), "friend all 500: everyone (Juniper too) clamps at 100")
	dbg.run("friend all -500")
	ok = true
	for id in dbg.villagers():
		if game.memory_of(id).friendship != 0:
			ok = false
	check(ok, "friend all -500: everyone clamps at 0")
	dbg.run("fact bram you owe me a fishing rod")
	var facts: Array = game.memory_of("bram").facts.map(func(f): return f["text"])
	check(facts.has("you owe me a fishing rod"), "fact bram <text>: Bram remembers it")
	dbg.run("fact juniper the hens are laying")
	facts = game.memory_of("juniper").facts.map(func(f): return f["text"])
	check(facts.has("the hens are laying"), "fact juniper <text>: Juniper remembers it")
	var r0: int = game.rumors.size()
	dbg.run("rumor wren the mayor lost his hat")
	check(game.rumors.size() == r0 + 1 and game.rumors[-1]["news"] == "the mayor lost his hat" and game.rumors[-1]["source"] == "wren",
		"rumor wren <text>: a new rumor starts with Wren")


# ---------- time and calendar ----------

func _test_time_commands() -> void:
	dbg.run("time 14:30")
	check(game.minute == 14 * 60 + 30, "time 14:30")
	dbg.run("time 9")
	check(game.minute == 9 * 60, "time 9")
	dbg.run("time 3")
	check(game.minute == 6 * 60, "time clamps to 6 AM")
	dbg.run("time 30")
	check(game.minute < game.PASS_OUT_MINUTE, "time clamps before pass-out")
	dbg.run("time 25")
	check(game.minute >= 24 * 60 and game.minute < game.PASS_OUT_MINUTE, "time 25 is after midnight, before 2 AM")
	dbg.run("time 10")
	dbg.run("day 10")
	check(game.day == 10, "day 10")
	dbg.run("day 0")
	check(game.day == 1, "day clamps to 1")
	var year_len: int = game.DAYS_PER_SEASON * game.SEASONS.size()
	for start in [1, 9, 30, 64]:
		for s in game.SEASONS:
			dbg.run("day %d" % start)
			var year: int = (start - 1) / year_len
			dbg.run("season " + s)
			var want: int = 1 + year * year_len + game.SEASONS.find(s) * game.DAYS_PER_SEASON
			if game.day != want or game.season() != s:
				check(false, "from day %d, season %s -> day %d (%s), wanted %d" % [start, s, game.day, game.season(), want])
	check(true, "season <name> lands on the first day of that season in the current year (16 cases)")
	dbg.run("season winter")
	check(game.season() == "winter" and game.season_name().to_lower().contains("winter"), "season winter: Game.season() is winter")
	dbg.run("season spring")
	var d0: int = game.day
	dbg.run("sleep")
	check(game.day == d0 + 1, "sleep ends the day (day %d -> %d)" % [d0, game.day])
	check(main.world.area == "farm", "sleep wakes you on the farm")
	main.hud.close_dialog()
	dbg.run("rain on")
	check(game.rain, "rain on")
	dbg.run("rain off")
	check(not game.rain, "rain off")
	dbg.run("rain")
	check(game.rain, "rain toggles")
	dbg.run("rain off")


# ---------- story ----------

func _test_story_commands() -> void:
	var story = root.get_node("Story")
	var listing: String = dbg.run("beats")
	check(story.beats.size() > 0 and listing.split("\n").size() == story.beats.size(), "beats lists every story beat (%d)" % story.beats.size())
	var b: Dictionary = story.beats[0]
	dbg.run("beat " + b["id"])
	await process_frame
	check(main.hud.is_open() and main.hud._dlg_title.text == b["title"], "beat %s opens a dialog titled '%s'" % [b["id"], b["title"]])
	main.hud.close_dialog()
	dbg.run("flag test_flag on")
	check(story.flags.has("test_flag"), "flag test_flag on")
	check(dbg.run("flag").contains("test_flag"), "flag with no name lists flags")
	dbg.run("flag test_flag off")
	check(not story.flags.has("test_flag"), "flag test_flag off")
	dbg.run("flag other")
	check(story.flags.has("other"), "flag <name> with no on/off sets it")
	dbg.run("flag other off")


# ---------- travel and the room ----------

func _explore_snapshot() -> Array:
	return [_total_xp("exploration"), int(game.skills["xp"]), int(game.skills["points"]["exploration"]),
		Array(S.data("exploration").get("seen_areas", [])).duplicate()]


func _test_travel_and_room() -> void:
	main.hud.close_dialog()
	dbg.run("tp town")
	check(main.world.area == "town" and main.player.tile == dbg.ARRIVE["town"], "tp town goes to the town arrival tile")
	dbg.run("tp town 24 20")
	check(main.world.area == "town" and main.player.tile == Vector2i(24, 20), "tp town 24 20 goes to that tile")
	var out: String = dbg.run("tp nowhere")
	check(main.world.area == "town" and out.contains("farm"), "tp to an unknown area lists the areas and stays put")
	out = dbg.run("tp town 0 0")
	check(main.player.tile == Vector2i(24, 20), "tp onto a wall tile is refused (%s)" % out)
	out = dbg.run("tp town 500 500")
	check(main.player.tile == Vector2i(24, 20), "tp off the map is refused (%s)" % out)
	main.player.dir = "left"
	var snap := _explore_snapshot()
	out = dbg.run("room")
	check(main.world.area == "debug" and main.player.tile == dbg.ROOM_SPAWN, "room goes to the debug room spawn")
	check(_explore_snapshot() == snap, "entering the room gives no Exploration XP and isn't a new place %s -> %s" % [snap, _explore_snapshot()])
	dbg.run("room")
	check(main.world.area == "town" and main.player.tile == Vector2i(24, 20), "room again goes back to the same area and tile")
	check(main.player.dir == "left", "... facing the same way")
	check(_explore_snapshot() == snap, "the round trip gives no Exploration XP %s -> %s" % [snap, _explore_snapshot()])
	# tp into the room also remembers where you were.
	dbg.run("tp debug")
	check(main.world.area == "debug", "tp debug")
	dbg.run("room")
	check(main.world.area == "town" and main.player.tile == Vector2i(24, 20), "after tp debug, room goes back to where you were")
	dbg.run("tp debug")
	dbg.run("tp forest")
	check(main.world.area == "forest", "tp forest from the room")
	dbg.run("room")
	check(main.world.area == "debug", "room from the forest goes to the room")
	dbg.run("room")
	check(main.world.area == "forest", "... and back to the forest")
	await process_frame


# ---------- monsters ----------

func _test_monster_commands() -> void:
	main.hud.close_dialog()
	dbg.run("tp debug")
	main.monsters.clear()
	dbg.run("spawn slime 3")
	check(main.monsters.list.size() == 3, "spawn slime 3 in the room: 3 monsters (%d)" % main.monsters.list.size())
	dbg.run("spawn king_slime")
	check(main.monsters.list.size() == 4 and main.monsters.list[-1]["kind"] == "king_slime", "spawn king_slime")
	dbg.run("spawn bat 999")
	check(main.monsters.list.size() <= 24, "spawn clamps the count to 20")
	dbg.run("clear")
	check(main.monsters.list.is_empty(), "clear removes every monster")
	check(dbg.run("spawn dragon").contains("slime"), "spawn <unknown> lists the kinds")


# ---------- save, help, unknown ----------

func _test_save_and_misc() -> void:
	game.delete_save()
	dbg.run("save")
	check(FileAccess.file_exists(game.SAVE_PATH), "save writes the save file")
	var extra := 0
	for rows in load("res://scripts/hooks.gd").call_all("debug_help"):  # feature systems' commands (hooks.gd)
		extra += (rows as Array).size()
	check(dbg.run("help").split("\n").size() == dbg.HELP.size() + extra, "help lists every command")
	check(dbg.run("help gold").contains("add gold"), "help gold shows the gold command")
	check(dbg.run("status").contains("Day %d" % game.day), "status shows the day")
	check(dbg.run("flurb").contains("Unknown"), "unknown command says so")
	check(dbg.run("") == "" and dbg.run("   ") == "", "empty line does nothing")
	check(dbg.run("GOLD 0").begins_with("Gold"), "commands are case-insensitive")


func _test_bad_args() -> void:
	var lines := ["give", "give nothing_here", "give nothing_here 5", "xp", "xp farming", "xp bogus 5", "level", "level farming",
		"level bogus 3", "points", "points bogus 3", "perk", "perk bogus", "perk all bogus", "perks bogus", "unperk",
		"unperk bogus", "friend", "friend nobody 5", "fact", "fact nobody hi", "fact mira", "rumor", "rumor nobody hi",
		"time", "time abc", "day", "season", "season monsoon", "beat", "beat bogus", "spawn", "tp", "tp town 3",
		"help zzz", "gold abc", "energy abc", "rain maybe", "flag"]
	var g0: int = game.gold
	var perks0: Dictionary = game.skills["perks"].duplicate()
	for l in lines:
		var out: String = dbg.run(l)
		check(out != "" and not out.begins_with("Unknown"), "bad args '%s' -> %s" % [l, out.split("\n")[0].left(70)])
	check(game.gold == g0, "bad args changed no gold")
	check(game.skills["perks"] == perks0, "bad args learned no perks")
	check(not dbg.run("perk all bogus").begins_with("Learned"), "perk all <bad skill> doesn't claim to learn anything")
	check(int(game.inv.get("nothing_here", 0)) == 0 and not game.inv.has("nothing_here"), "give <bad id> adds nothing")
	game.energy = game.max_energy


# ---------- the room's stations ----------

func _reset_to_room() -> void:
	main.hud.close_dialog()
	if main.hud.skills_open():
		main.hud.skills.close()
	if main.world.area != "debug":
		dbg.run("tp debug")
	main.monsters.clear()
	dbg.god = true


## Opens a menu with open_fn, then presses each of its buttons in turn (reopening it before each).
func _press_all(name: String, open_fn: Callable) -> void:
	_reset_to_room()
	open_fn.call()
	var n: int = main.hud.choice_count()
	var title: String = main.hud._dlg_title.text
	check(main.hud.is_open() and n > 1, "%s opens a dialog '%s' with %d buttons" % [name, title, n])
	var bad := []
	for i in n:
		_reset_to_room()
		open_fn.call()
		var label: String = main.hud._choices[i]["label"]
		var day0: int = game.day
		main.hud.pick(i)
		await process_frame
		var ok := true
		if label == "Close":
			ok = not main.hud.is_open()
		elif main.world.area != "debug" or game.day != day0:
			ok = true  # travel or sleep: it went somewhere
		elif main.hud.skills_open():
			ok = not main.hud._dlg.visible
		else:
			ok = main.hud.is_open()  # the menu reopened, or a sub-menu / story beat opened
		if not ok:
			bad.append(label)
	check(bad.is_empty(), "%s: all %d buttons work %s" % [name, n, bad])
	_reset_to_room()


func _test_stations() -> void:
	_reset_to_room()
	var slot := {"id": "hoe"}
	var objs: Array = A.OBJECTS["debug"]
	for o in objs:
		var obj: Dictionary = A.object_at("debug", Vector2i(o[1], o[2]))
		check(not obj.is_empty(), "%s: object_at finds it" % o[0])
		if obj.get("use", "") != "debug":
			_reset_to_room()
			main._use_object(obj, slot)  # the note and the dummy: just don't crash
			continue
		await _press_all("%s (%s)" % [o[0], obj.get("station", "")], func(): main._use_object(obj, slot))
	# Sub-menus.
	for k in S.SKILLS:
		var key: String = k
		await _press_all("skill menu %s" % k, func(): dbg._one_skill_menu(key))
	await _press_all("story board page 2", func(): dbg._story_menu(1))

	# Menus refresh after each button: +1 level twice is +2, labels and text show new numbers.
	_reset_to_room()
	dbg.run("level combat 4")
	dbg._one_skill_menu("combat")
	main.hud.pick(0)
	main.hud.pick(0)
	check(S.skill_level("combat") == 6, "skill menu: +1 level twice goes 4 -> 6 (got %d)" % S.skill_level("combat"))
	check(main.hud._dlg_title.text.contains("level 6"), "skill menu title shows the new level ('%s')" % main.hud._dlg_title.text)
	_reset_to_room()
	dbg.run("friend all -500")
	var bench: Dictionary = A.object_at("debug", _obj_tile("dbg_people"))
	main._use_object(bench, slot)
	main.hud.pick(0)  # Everyone +20
	var labels: Array = main.hud._choices.map(func(c): return c["label"])
	check(labels.has("Mira +20 (20)"), "friendship bench labels show the new friendship %s" % [labels])
	_reset_to_room()
	var lamp: Dictionary = A.object_at("debug", _obj_tile("dbg_time"))
	main._use_object(lamp, slot)
	main.hud.pick(1)  # Noon
	check(main.hud._dlg_text.text.contains(game.fmt_time()), "clock lamp text shows the new time ('%s')" % main.hud._dlg_text.text)
	# The perk well's skill-tree button opens the skills screen and leaves it open.
	_reset_to_room()
	main._use_object(A.object_at("debug", _obj_tile("dbg_perks")), slot)
	main.hud.pick(3)
	await process_frame
	check(main.hud.skills_open() and not main.hud._dlg.visible, "perk well: 'Open the skill trees' shows the skills screen, no dialog on top")
	# A story beat from the board doesn't leave the next station button closing its menu.
	_reset_to_room()
	main._use_object(A.object_at("debug", _obj_tile("dbg_story")), slot)
	main.hud.pick(0)
	_reset_to_room()
	main._use_object(A.object_at("debug", _obj_tile("dbg_rest")), slot)
	main.hud.pick(0)  # Full energy
	check(main.hud.is_open() and main.hud._dlg_title.text == "Rest flowers", "after a story beat, station menus still reopen after a button")
	_reset_to_room()
	dbg.god = false


func _obj_tile(kind: String) -> Vector2i:
	for o in A.OBJECTS["debug"]:
		if o[0] == kind:
			return Vector2i(o[1], o[2])
	return Vector2i(-1, -1)
