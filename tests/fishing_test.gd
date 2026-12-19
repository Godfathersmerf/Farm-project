## Headless checks for fishing: which fish bite where and when, the minigame, catching,
## shipping and getting paid, saving, and Bram hearing about a rare catch.
##   godot --headless --path . -s tests/fishing_test.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _ids(opts: Array) -> Array:
	return opts.map(func(o): return o[0])


func _run() -> void:
	var game = root.get_node("Game")
	game.delete_save()
	game.new_game()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var hud = main.hud
	var p = main.player
	var mg = main.fishing_game

	# --- which fish bite where and when ---
	check(Fishing.spot_for("farm") == "pond" and Fishing.spot_for("town") == "river", "farm has the pond, town has the river")
	var morning: Array = _ids(Fishing.biting("pond", 7 * 60, "spring", false))
	check(morning.has("koi") and morning.has("sunfish") and not morning.has("catfish"), "spring morning pond: koi and sunfish, no catfish")
	var night: Array = _ids(Fishing.biting("pond", 23 * 60, "spring", false))
	check(night.has("catfish") and not night.has("sunfish"), "night pond: catfish, no sunfish")
	check(not _ids(Fishing.biting("pond", 7 * 60, "summer", false)).has("koi"), "no koi in summer")
	check(_ids(Fishing.biting("river", 13 * 60, "summer", false)).has("perch"), "summer afternoon river: perch")
	check(not _ids(Fishing.biting("river", 17 * 60, "spring", false)).has("pike"), "pike only in the rain")
	check(_ids(Fishing.biting("river", 17 * 60, "spring", true)).has("pike"), "pike in the rain")
	for spot in ["pond", "river"]:
		for h in range(6, 26):
			for season in ["spring", "summer", "fall", "winter"]:
				if Fishing.pick(spot, h * 60, season, false) == "":
					check(false, "something bites at %s %d:00 in %s" % [spot, h, season])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen := {}
	for i in 400:
		seen[Fishing.pick("river", 21 * 60, "spring", true, rng)] = true
	check(seen.has("eel") and seen.has("chub") and seen.has("pike") and not seen.has("trout"), "rainy river at 9 PM: eel, chub, pike; no trout")
	check(Fishing.current_season() == "spring", "no seasons in the game yet: spring")

	# --- the minigame by itself ---
	mg.start("carp", 1, "the farm pond", "", 0.5)
	mg.press()
	check(not mg.active, "pressing before the bite scares the fish off")
	var result := []
	var on_done := func(id, caught, _r): result.append([id, caught])
	mg.finished.connect(on_done)
	mg.start("carp", 1, "the farm pond", "", 0.1)
	mg._process(0.2)
	check(mg.phase == "bite", "the bite comes after the wait")
	mg._process(2.0)
	check(not mg.active and result[-1] == ["carp", false], "waiting too long after the bite loses it")
	mg.start("carp", 1, "the farm pond", "", 0.0)
	mg._process(0.01)
	mg.press()
	check(mg.phase == "reel", "pressing on the bite hooks the fish")
	for i in 3:
		mg.marker = 0.0 if mg.zone_start > 0.5 else 1.0  # well outside the calm zone
		if mg.in_zone():
			mg.marker = mg.zone_start + mg.zone_size + 0.01
		mg.press()
	check(not mg.active and result[-1] == ["carp", false], "three slips lose the fish")
	mg.finished.disconnect(on_done)

	# --- casting in the game ---
	var rod: int = -1
	for i in game.SLOTS.size():
		if game.SLOTS[i]["id"] == "rod":
			rod = i
	check(rod >= 0, "the rod is on the hotbar")
	game.sel = rod
	game.minute = 7 * 60
	p.place(Vector2i(7, 4), "down")
	main.act()
	check(not mg.active, "no fishing away from water")
	p.place(Vector2i(17, 9), "down")  # the farm pond is below
	var e0: int = game.energy
	main.act()
	check(mg.active and game.energy == e0 - Fishing.CAST_ENERGY, "casting at the pond starts the minigame and costs energy")
	check(Fishing.FISH[mg.fish_id]["spot"] == "pond", "a pond fish is on the line")
	main.act()
	check(game.energy == e0 - Fishing.CAST_ENERGY, "Use doesn't cast again while fishing")
	await _land(mg)
	var id: String = mg.fish_id
	check(game.fishing["bag"].get(id, 0) == 1, "caught fish goes in the bag")
	check(hud.is_open() and hud._dlg_title.text.contains("(new!)"), "catch dialog, marked new")
	check(game.state_of("bram")["log"].any(func(e): return e["kind"] == "fish"), "Bram remembers your first fish")
	hud.close_dialog()

	# a rare fish starts gossip
	var r0: int = game.rumors.size()
	main._on_fish_done("koi", true, "")
	check(game.rumors.size() == r0 + 1 and game.memory_of("bram").facts.any(func(f): return String(f["text"]).contains("Golden Koi")), "a rare catch reaches Bram and the gossip")
	hud.close_dialog()

	# --- ship and get paid ---
	p.place(Vector2i(8, 3), "up")
	game.sel = 0
	main.act()
	check(Fishing.bag_count(game.fishing) == 0 and game.fishing["bin"].get("koi", 0) == 1, "fish go in the shipping bin")
	var want: int = Fishing.FISH[id]["sell"] + Fishing.FISH["koi"]["sell"]
	var g0: int = game.gold
	var shipped0: int = game.stats["shipped"]
	game.end_day(false)
	check(game.gold == g0 + want, "paid for the fish overnight (%dg)" % want)
	check(game.stats["shipped"] == shipped0, "fish don't count as crops shipped")
	check(hud._dlg_text.text.contains("golden koi"), "day summary lists the fish")
	hud.close_dialog()

	# --- town river ---
	main.go_to_area("town", Vector2i(38, 20), "right")
	game.sel = rod
	game.minute = 10 * 60
	main.act()
	check(mg.active and Fishing.FISH[mg.fish_id]["spot"] == "river", "casting at the town river")
	mg.cancel()
	main.go_to_area("town", Vector2i(22, 17), "right")  # facing the fountain
	main.act()
	check(not mg.active, "no fishing in the fountain")

	# --- saving ---
	game.fishing["bag"]["trout"] = 2
	game.save_game()
	game.new_game()
	check(Fishing.bag_count(game.fishing) == 0, "new game: empty bag")
	game.load_game()
	check(game.fishing["bag"].get("trout", 0) == 2 and game.fishing["caught"].get("koi", 0) == 1, "fish bag and catch log save and load")
	check(Fishing.state_from(null)["bag"].is_empty(), "old saves without fishing load with an empty bag")

	game.delete_save()
	print("FAILED %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)


## Play the minigame perfectly: wait for the bite, hook, reel in the calm zone.
func _land(mg) -> void:
	while mg.phase == "wait":
		mg._process(0.1)
	mg.press()
	while mg.active:
		mg.marker = mg.zone_start + mg.zone_size / 2.0
		mg.press()
	await process_frame
