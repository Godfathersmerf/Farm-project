## Exploration skill tree (scripts/skills/exploration.gd): perk data, XP from walking, new places,
## chopping and fishing, and every perk's effect in the real game code.
##   godot --headless --path . -s tests/exploration_skill_test.gd
extends SceneTree

const TREE := Vector2i(23, 2)    # a tree inside the farm, with grass below it
const BELOW := Vector2i(23, 3)

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _slot(game, id: String) -> int:
	for i in game.SLOTS.size():
		if game.SLOTS[i]["id"] == id:
			return i
	return -1


func _xp(game) -> int:
	var sk: Dictionary = game.skills["skills"]["exploration"]
	var S = load("res://scripts/skills.gd")
	var total := int(sk["xp"])
	for l in range(1, int(sk["level"])):
		total += S.skill_need(l)
	return total


func _run() -> void:
	var game = root.get_node("Game")
	var S = load("res://scripts/skills.gd")
	var X = load("res://scripts/skills/exploration.gd")
	var WoodR = load("res://scripts/wood.gd")
	var FishingR = load("res://scripts/fishing.gd")
	game.delete_save()
	game.new_game()
	game.rain = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var p = main.player
	var hud = main.hud

	# --- the tree's data ---
	var perks: Array = S.tree("exploration")
	check(perks.size() == 12, "12 exploration perks are registered with the framework")
	check(X.HINT != "", "the tree has a hint line")
	var cells := {}
	var ok := true
	for pk in perks:
		ok = ok and String(pk["id"]).begins_with("explore_")
		for stat in pk["effects"]:
			ok = ok and (String(stat).begins_with("explore_") or stat == "max_energy")
		cells["%d,%d" % [pk["row"], pk["col"]]] = true
		for r in pk["requires"]:
			ok = ok and not S.perk(r).is_empty() and int(S.perk(r)["row"]) < int(pk["row"])
	check(ok, "ids and stats are prefixed; every requirement exists and sits above")
	check(cells.size() == 12, "every perk has its own grid cell")

	# --- XP from use ---
	var x0 := _xp(game)
	X.on_walked(16.0 * X.WALK_TILES * 3)
	check(_xp(game) == x0 + 3 * X.XP["walk"], "walking 36 tiles gives 3 XP")
	x0 = _xp(game)
	X.on_frame(p, "farm")
	p.px += Vector2(8, 0)
	X.on_frame(p, "farm")
	check(float(S.data("exploration")["walk_px"]) >= 8.0, "on_frame counts the ground walked each frame")
	var before: float = float(S.data("exploration")["walk_px"])
	p.px += Vector2(200, 0)
	X.on_frame(p, "farm")
	check(float(S.data("exploration")["walk_px"]) == before, "being placed far away isn't walking")

	x0 = _xp(game)
	main.go_to_area("town", Vector2i(38, 20), "right")
	check(_xp(game) == x0 + X.XP["new_area"], "first visit to town: +%d XP" % X.XP["new_area"])
	x0 = _xp(game)
	main.go_to_area("farm", Vector2i(3, 4))
	main.go_to_area("town", Vector2i(38, 20), "right")
	check(_xp(game) == x0 + 2 * X.XP["area"], "later trips give a little XP each")
	check(S.data("exploration")["seen_areas"].has("town"), "places you've been are remembered")
	main.go_to_area("farm", Vector2i(3, 4))

	var axe := _slot(game, "axe")
	game.sel = axe
	p.place(BELOW, "up")
	x0 = _xp(game)
	main.act()
	main.act()
	main.act()
	check(WoodR.is_stump("farm", TREE), "three swings fell a tree without perks")
	check(_xp(game) == x0 + 3 * X.XP["swing"] + X.XP["felled"], "chopping: XP per swing plus a bonus for felling")

	var rod := _slot(game, "rod")
	game.sel = rod
	game.minute = 7 * 60
	p.place(Vector2i(17, 9), "down")
	x0 = _xp(game)
	main.act()
	check(main.fishing_game.active and _xp(game) == x0 + X.XP["cast"], "a cast gives XP")
	main.fishing_game._finish(false, "test")
	x0 = _xp(game)
	main._on_fish_done("koi", true, "")
	hud.close_dialog()
	check(_xp(game) == x0 + X.XP["catch"] * 3, "a rare catch gives 3x the catch XP")

	# --- perks change the game ---
	game.skills["skills"]["exploration"]["level"] = 20
	game.skills["points"]["exploration"] = 40
	check(S.why_not("explore_forager").begins_with("Needs"), "Forager needs Trail Legs first")
	var all_ok := true
	for id in ["explore_trail_legs", "explore_trail_legs", "explore_steady_axe", "explore_light_cast",
			"explore_forager", "explore_lumberjack", "explore_patient_angler", "explore_keen_eye",
			"explore_forester", "explore_fishers_luck", "explore_wayfarer", "explore_second_wind", "explore_anglers_pride"]:
		all_ok = S.learn(id) and all_ok
	check(all_ok, "every perk can be learned in order")

	X.on_frame(p, "farm")
	check(is_equal_approx(p.speed, 16.0 / 0.15 * 1.35), "walk speed: Trail Legs x2 + Wayfarer = 35% faster")
	check(is_equal_approx(p.step_time, 0.15 / 1.35), "tap-to-walk steps are faster too")
	check(game.max_energy == 120, "Woodland Lungs: +20 max energy")

	var tree2 := Vector2i(24, 2)
	game.sel = axe
	game.energy = 100
	var w0: int = int(game.inv["wood"])
	p.place(Vector2i(24, 3), "up")
	main.act()
	check(game.energy == 98, "Steady Axe: a swing costs 2 energy")
	main.act()
	check(WoodR.is_stump("farm", tree2), "Lumberjack: 2 swings fell a tree")
	check(int(game.inv["wood"]) == w0 + WoodR.YIELD + 2, "Forester: +2 wood")
	check(int(game.trees[WoodR.key("farm", tree2)]["stump"]) == 3, "Forester: stump regrows in 3 days")
	var seeds0 := 0
	for c in game.CROPS:
		seeds0 += int(game.inv.get(c + "_seed", 0))
	check(X.tree_drop(null, true) != "", "Keen Eye: a felled tree can drop seeds")
	var seeds1 := 0
	for c in game.CROPS:
		seeds1 += int(game.inv.get(c + "_seed", 0))
	check(seeds1 == seeds0 + 1, "the dropped packet is in your bag")

	check(is_equal_approx(X.forage_chance(), 0.24), "Forager + Keen Eye: 24% find chance every 12 tiles")
	var g0: int = game.gold
	var wood0: int = int(game.inv["wood"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var kinds := {}
	for i in 30:
		var f: Dictionary = X.forage(rng, true)
		kinds[f.get("kind", "")] = true
	check(kinds.has("seeds") and kinds.has("gold") and kinds.has("wood"), "finds can be seeds, gold or wood")
	check(game.gold > g0 and int(game.inv["wood"]) > wood0, "finds go to the player")

	game.sel = rod
	game.energy = 50
	game.minute = 7 * 60
	p.place(Vector2i(17, 9), "down")
	main.act()
	check(game.energy == 49, "Light Cast: casting costs 1 energy")
	main.fishing_game._finish(false, "test")
	check(X.ice_energy(FishingR.ICE_EXTRA) == 0, "Old Fisher's Luck: ice is free")
	var koi_w := 0
	for o in FishingR.biting("pond", 7 * 60, "spring", false):
		if o[0] == "koi":
			koi_w = o[1]
	check(koi_w == 3, "Old Fisher's Luck: rare koi bite 3x as often")
	var L: Dictionary = X.minigame_level({"zone": 0.2, "speed": 1.0, "reels": 3, "hook": 1.0})
	check(L["zone"] > 0.2 and L["speed"] < 1.0 and L["hook"] > 1.0 and L["reels"] == 3, "Patient Angler: easier minigame")
	main.fishing_game.level = 3
	check(main.fishing_game._tuning()["zone"] > main.fishing_game.LEVELS[3]["zone"], "the minigame uses the easier tuning")

	game.fishing["bin"] = {"sunfish": 2}
	var sold: Array = []
	var pay: Array = FishingR.payout(game.fishing, sold)
	check(int(pay[0]) == 2 * int(round(30 * 1.25)), "Angler's Pride: fish sell for 25% more")

	game.end_day(false)
	check(game.energy == game.max_energy + 20, "Wayfarer: wake with 20 energy over the max")

	# --- saving ---
	game.save_game()
	var seen: Array = S.data("exploration")["seen_areas"].duplicate()
	game.new_game()
	check(not S.has("explore_wayfarer"), "a new game has no perks")
	game.load_game()
	check(S.has("explore_wayfarer") and S.rank("explore_trail_legs") == 2, "perks survive save/load")
	check(Array(S.data("exploration").get("seen_areas", [])) == seen, "visited places survive save/load")

	game.delete_save()
	print("FAILED %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)
