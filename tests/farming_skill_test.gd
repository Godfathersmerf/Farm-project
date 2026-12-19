## Headless checks for the farming skill tree (perk data, usage XP, every perk's effect):
##   godot --headless --path . -s tests/farming_skill_test.gd
## Perks are set straight in Game.skills["perks"] so each effect can be checked on its own;
## one check goes through Skills.learn() to prove the tree is wired into the framework.
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _night(main, game) -> void:
	game.end_day(false)
	main.hud.close_dialog()


## Stands the player just left of the field tile `c`, facing it.
func _face(main, c: Vector2i, dir := "right") -> void:
	var p = main.player
	var offs := {"right": Vector2i(-1, 0), "left": Vector2i(1, 0), "up": Vector2i(0, 1), "down": Vector2i(0, -1)}
	p.tile = c + offs[dir]
	p.dir = dir


func _run() -> void:
	var FS = load("res://scripts/skills/farming.gd")
	var S = load("res://scripts/skills.gd")
	var game = root.get_node("Game")
	game.delete_save()
	game.new_game()

	# ---- data, as the framework sees it ----
	var tree: Array = S.tree("farming")
	check(tree.size() == 10 and FS.PERKS.size() == 10, "the framework registers all 10 farming perks")
	var ok := true
	var cells := {}
	for p in tree:
		ok = ok and String(p["id"]).begins_with("farm_") and not p["effects"].is_empty() and p["desc"] != ""
		for st in p["effects"]:
			ok = ok and String(st).begins_with("farm_")
		cells["%d,%d" % [p["row"], p["col"]]] = true
		for r in p["requires"]:
			ok = ok and FS.PERKS.has(r) and int(FS.PERKS[r]["row"]) < int(p["row"])
	check(ok, "ids and stats use farm_, every perk has effects, requirements sit above")
	check(cells.size() == 10, "no two perks share a grid cell")
	check(FS.HINT != "Coming soon.", "the tree has a hint")
	check(S.why_not("farm_evergreen").begins_with("Needs"), "the capstone is locked on a new game")
	S.add_xp("farming", 20)
	check(S.learn("farm_green_thumb") and S.rank("farm_green_thumb") == 1, "Skills.learn takes Green Thumb with a farming point")
	game.new_game()
	game.rain = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var hud = main.hud
	var field_tiles: Array = []
	for y in range(main.world.H if "H" in main.world else 40):
		for x in range(60):
			if main.world.tile(Vector2i(x, y)) == "f":
				field_tiles.append(Vector2i(x, y))
	check(field_tiles.size() >= 9, "found the field")
	# three tiles in a vertical line, player faces the middle one from the left
	var mid: Vector2i
	for t in field_tiles:
		if field_tiles.has(t + Vector2i.UP) and field_tiles.has(t + Vector2i.DOWN) and field_tiles.has(t + Vector2i.LEFT):
			mid = t
			break
	var top: Vector2i = mid + Vector2i.UP
	var bot: Vector2i = mid + Vector2i.DOWN

	var xp0 := func() -> int: return int(game.skills["xp"])
	var before: int = xp0.call()
	# ---- usage XP, no perks ----
	FS.roll_override = 0.99
	game.sel = main._slot_index("hoe")
	for t in [top, mid, bot]:
		_face(main, t)
		var e: int = game.energy
		main.act()
		check(game.energy == e - 2, "tilling costs 2 energy without Light Hoe")
	if true:
		check(xp0.call() - before == 6, "3 tills give 6 farming XP")
	game.sel = main._slot_index("radish_seed")
	_face(main, mid)
	main.act()
	check(game.field[game.key(mid)]["crop"] == "radish", "planted a radish")
	if true:
		check(xp0.call() - before == 8, "planting gives 2 XP")
	game.sel = main._slot_index("can")
	var w: int = game.water
	main.act()
	check(game.field[game.key(mid)]["water"] and game.water == w - 1, "watering uses water")
	check(not game.field[game.key(top)]["water"], "no Wide Spray: the tile beside stays dry")
	if true:
		check(xp0.call() - before == 9, "watering gives 1 XP")

	# ---- perks ----
	game.skills["perks"] = {"farm_light_hoe": 1, "farm_steady_pour": 2, "farm_wide_spray": 1, "farm_green_thumb": 2,
		"farm_seed_saver": 2, "farm_field_hand": 2, "farm_market_savvy": 2}
	# Light Hoe
	game.sel = main._slot_index("hoe")
	var spare: Vector2i = mid + Vector2i.LEFT
	_face(main, spare, "up")
	main.player.tile = spare + Vector2i.DOWN
	if game.field.has(game.key(spare)):
		game.field.erase(game.key(spare))
	var e2: int = game.energy
	main.act()
	check(game.field.has(game.key(spare)) and game.energy == e2 - 1, "Light Hoe: tilling costs 1 energy")
	# Steady Pour (roll 0.1 < 0.5) + Wide Spray
	game.field[game.key(mid)]["water"] = false
	game.sel = main._slot_index("can")
	_face(main, mid)
	w = game.water
	var e3: int = game.energy
	FS.roll_override = 0.1
	main.act()
	check(game.water == w and game.energy == e3, "Steady Pour: a lucky pour costs no water or energy")
	check(game.field[game.key(top)]["water"] and game.field[game.key(bot)]["water"], "Wide Spray: tiles above and below the faced one get water")
	# Market Savvy
	check(game.sell_price("radish") == 48, "Market Savvy 2: radish sells for 48 instead of 40")
	check(game.sell_price("wood") == 8, "Market Savvy leaves wood alone")
	# harvest: Green Thumb, Seed Saver, Field Hand
	game.field[game.key(mid)]["age"] = 3
	game.energy = 50
	var r: int = game.inv["radish"]
	var s: int = game.inv["radish_seed"]
	before = xp0.call()
	FS.roll_override = 0.1
	main.act()
	check(game.inv["radish"] == r + 2, "Green Thumb: harvest gave an extra radish")
	check(game.inv["radish_seed"] == s + 1, "Seed Saver: harvest gave back a seed")
	check(game.energy == 52, "Field Hand 2: harvest gave back 2 energy")
	check(xp0.call() - before == 6, "harvesting a radish gives 3 + 3 grow days XP")
	FS.roll_override = 0.99
	game.field[game.key(mid)] = {"water": false, "crop": "radish", "age": 3}
	r = game.inv["radish"]
	main.act()
	check(game.inv["radish"] == r + 1, "unlucky roll: just the one radish")

	# shipping XP and price paid overnight
	game.inv["radish"] = 0
	game.bin["radish"] = 5
	var g: int = game.gold
	before = xp0.call()
	# overnight growth: Rich Soil and Morning Dew
	game.skills["perks"]["farm_rich_soil"] = 2
	game.skills["perks"]["farm_morning_dew"] = 1
	game.field[game.key(top)] = {"water": true, "crop": "pumpkin", "age": 0}
	game.field[game.key(bot)] = {"water": false, "crop": "pumpkin", "age": 0}
	FS.roll_override = 0.1
	_night(main, game)
	check(game.gold - g == 5 * 48, "shipped radishes paid at the Market Savvy price")
	check(xp0.call() - before == 5, "shipping 5 crops gives 5 XP")
	check(int(game.field[game.key(top)]["age"]) == 2, "Rich Soil: a watered crop grew two days")
	check(int(game.field[game.key(bot)]["age"]) == 1, "Morning Dew: an unwatered crop grew anyway")
	FS.roll_override = 0.99
	game.rain = false
	for k in game.field:
		game.field[k]["water"] = false
	_night(main, game)
	check(int(game.field[game.key(bot)]["age"]) == 1, "Morning Dew can miss")
	game.field[game.key(top)] = {"water": true, "crop": "radish", "age": 2}
	_night(main, game)
	check(int(game.field[game.key(top)]["age"]) == 3, "growth never passes the crop's days")

	# Evergreen: season change (day 7 -> 8, spring -> summer) keeps radish alive
	game.day = 7
	game.field[game.key(top)] = {"water": false, "crop": "radish", "age": 1}
	game.skills["perks"]["farm_evergreen"] = 1
	_night(main, game)
	check(game.season() == "summer" and game.field[game.key(top)]["crop"] == "radish", "Evergreen: radish survives into summer")
	game.skills["perks"].erase("farm_evergreen")
	game.day = 14
	game.endless = true
	game.field[game.key(top)] = {"water": false, "crop": "tomato", "age": 1}
	_night(main, game)
	check(game.season() == "fall" and game.field[game.key(top)].get("dead", false), "without Evergreen, the tomato withers in fall")
	# clearing with Light Hoe is free
	game.sel = main._slot_index("hoe")
	_face(main, top)
	var e4: int = game.energy
	main.act()
	check(not game.field[game.key(top)].get("dead", false) and game.energy == e4, "Light Hoe: clearing a withered plant is free")
	FS.roll_override = -1.0
	_finish()


func _finish() -> void:
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
