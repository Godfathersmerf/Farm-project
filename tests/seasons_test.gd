## Headless checks of seasons and the seasonal seeds:
##   godot --headless --path . -s tests/seasons_test.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _slot_crops(game) -> Array:
	var out := []
	for s in game.SLOTS:
		if s.has("crop"):
			out.append(s["crop"])
	return out


func _sleep(game, hud) -> void:
	game.end_day(false)
	hud.close_dialog()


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
	var N: int = game.DAYS_PER_SEASON

	# calendar
	check(game.season() == "spring" and game.day_of_season() == 1, "day 1 is spring 1")
	check(game.season_of(N) == "spring" and game.season_of(N + 1) == "summer", "summer starts on day %d" % (N + 1))
	check(game.season_of(2 * N + 1) == "fall" and game.season_of(3 * N + 1) == "winter", "then fall, then winter")
	check(game.season_of(4 * N + 1) == "spring", "and back to spring next year")
	check(hud._top_labels["day"].text == "Spring 1", "top bar shows the season and day")

	# every crop has art and at least one season
	for c in game.CROPS:
		var ok: bool = not game.CROPS[c]["seasons"].is_empty()
		for f in ["crops/%s_stages.png" % c, "crops/%s_item.png" % c, "ui/seeds_%s.png" % c]:
			ok = ok and ResourceLoader.exists("res://art/" + f)
		check(ok, "%s has seasons and art" % c)
	check(ResourceLoader.exists("res://art/tiles/grass_seasons.png") and ResourceLoader.exists("res://art/crops/withered.png"), "season tiles exist")

	# hotbar: the first slots are the same as before seasons (old tests and muscle memory)
	var ids := []
	for s in game.SLOTS:
		ids.append(s["id"])
	check(ids.slice(0, 8) == ["hoe", "can", "axe", "rod", "pick", "radish_seed", "carrot_seed", "pumpkin_seed"], "spring hotbar: tools first (hoe, can, axe, rod, pickaxe), then radish, carrot, pumpkin")
	check("strawberry" in _slot_crops(game) and not ("tomato" in _slot_crops(game)), "spring hotbar has strawberries, not tomatoes")

	# shop only sells this season's seeds
	game.gold = 1000
	check(not game.buy_seeds("tomato", 1), "can't buy tomato seeds in spring")
	check(game.buy_seeds("strawberry", 2) and game.inv["strawberry_seed"] == 2, "can buy strawberry seeds in spring")
	game.minute = 600
	p.place(Vector2i(15, 3), "up")
	main.act()
	var labels := []
	for ch in hud._choices:
		labels.append(ch["label"])
	var joined := " | ".join(labels)
	check(joined.contains("Strawberry") and not joined.contains("Tomato"), "stall lists spring seeds only")
	check(hud._dlg_text.text.contains("Coming in Summer"), "stall says what comes next season")
	hud.pick_escape()

	# plant a strawberry (spring only) and a pumpkin (spring to fall) late in spring
	game.day = N - 1
	game.inv["pumpkin_seed"] = 1
	for c in [Vector2i(6, 6), Vector2i(7, 6)]:
		game.field[game.key(c)] = {"water": false, "crop": "", "age": 0}
	p.place(Vector2i(6, 5), "down")
	game.sel = ids.find("strawberry_seed")
	main.act()
	check(game.field["6,6"]["crop"] == "strawberry", "planted a strawberry")
	check(hud._toast_label.text.contains("Careful: Spring ends"), "warned that spring ends before it's ripe")
	p.place(Vector2i(7, 5), "down")
	game.sel = ids.find("pumpkin_seed")
	main.act()
	check(game.field["7,6"]["crop"] == "pumpkin" and not hud._toast_label.text.contains("Careful"), "no warning for pumpkin, it grows in summer too")

	# season change: the strawberry withers, the pumpkin keeps growing
	game.field["6,6"]["water"] = true
	game.field["7,6"]["water"] = true
	var got := {}
	game.day_ended.connect(func(s): got.merge(s, true), CONNECT_ONE_SHOT)
	_sleep(game, hud)  # night of day N-1
	game.day_ended.connect(func(s): got.merge(s, true), CONNECT_ONE_SHOT)
	_sleep(game, hud)  # night of day N: summer
	check(game.season() == "summer" and game.day_of_season() == 1, "it's summer 1")
	check(got.get("new_season", "") == "summer" and got.get("withered", 0) == 1, "day summary reports 1 withered crop")
	check(game.field["6,6"]["crop"] == "" and game.field["6,6"].get("dead", false), "strawberry withered")
	check(game.field["7,6"]["crop"] == "pumpkin" and int(game.field["7,6"]["age"]) >= 1, "pumpkin survived")

	# summer hotbar: summer seeds, plus the strawberry seed still in the bag (greyed out)
	var crops := _slot_crops(game)
	check("tomato" in crops and "melon" in crops and "corn" in crops and "sunflower" in crops, "summer hotbar has tomato, melon, corn, sunflower")
	check(crops.find("strawberry") > crops.find("melon"), "out-of-season seeds you hold go at the end")
	check(hud._top_labels["day"].text == "Summer 1", "top bar says Summer 1")

	# can't plant out of season, and can't plant on a withered tile until it's cleared
	game.field["8,6"] = {"water": false, "crop": "", "age": 0}
	p.place(Vector2i(8, 5), "down")
	game.sel = game.SLOTS.map(func(s): return s["id"]).find("strawberry_seed")
	main.act()
	check(game.field["8,6"]["crop"] == "" and hud._toast_label.text.contains("only grow in Spring"), "strawberries can't be planted in summer")
	game.inv["tomato_seed"] = 2
	p.place(Vector2i(6, 5), "down")
	game.sel = game.SLOTS.map(func(s): return s["id"]).find("tomato_seed")
	main.act()
	check(game.field["6,6"]["crop"] == "", "can't plant on a withered plant")
	game.sel = 0
	main.act()
	check(not game.field["6,6"].get("dead", false), "the hoe clears the withered plant")
	game.sel = game.SLOTS.map(func(s): return s["id"]).find("tomato_seed")
	main.act()
	check(game.field["6,6"]["crop"] == "tomato", "then a tomato can go in")

	# new crops sell and can be given as gifts
	game.inv["tomato"] = 2
	p.place(Vector2i(8, 3), "up")
	main.act()
	check(game.bin["tomato"] == 2, "tomatoes go in the shipping bin")
	var g0: int = game.gold
	_sleep(game, hud)
	check(game.gold == g0 + 2 * int(game.CROPS["tomato"]["sell"]), "tomatoes paid overnight")
	game.inv["melon"] = 1
	var line: String = main.lines.gift("melon")
	check(line.contains("melon") and game.inv["melon"] == 0, "Juniper takes a melon")
	game.inv["corn"] = 1
	var f0: int = game.memory_of("bram").friendship
	line = load("res://scripts/folk_lines.gd").gift("bram", "corn")
	check(line.contains("Corn") and game.inv["corn"] == 0 and game.memory_of("bram").friendship == f0 + 16, "Bram loves corn")
	var all_ok := true
	for id in Cast.FOLK:
		for c in game.CROPS:
			all_ok = all_ok and Cast.FOLK[id]["gifts"].has(c)
	for c in game.CROPS:
		all_ok = all_ok and main.lines.GIFTS.has(c)
	check(all_ok, "every villager has a reaction to every crop")

	# winter: snow, kale only, and the trees and grass change (drawing must not error)
	game.day = 3 * N
	game.field["9,6"] = {"water": true, "crop": "corn", "age": 1}
	_sleep(game, hud)
	check(game.season() == "winter", "it's winter")
	check(game.field["9,6"]["crop"] == "" and game.field["9,6"]["dead"], "corn withers in winter")
	check(_slot_crops(game)[0] == "kale" and not game.in_season("radish"), "winter hotbar starts with kale, radish is out of season")
	await process_frame
	check(main.night.color.b > main.night.color.r, "winter tint is cool")
	game.rain = true
	game.changed.emit()
	main.world.queue_redraw()
	await process_frame
	await process_frame
	check(hud._top_labels["weather"].text == "Snow", "rain is snow in winter")

	# season facts for the story director and the AI
	var snap: Dictionary = root.get_node("Story").world.snapshot()
	check(snap.get("season") == "winter" and snap.get("season_day") == 1, "story director sees the season")
	check(main._ctx()["season"] == "Winter", "the AI is told the season")

	# save / load keeps withered tiles and the new crops
	game.inv["kale_seed"] = 3
	game.save_game()
	game.new_game()
	check(game.load_game() and game.field["9,6"].get("dead", false) and game.inv["kale_seed"] == 3, "save and load keep withered plants and new seeds")
	check(game.season() == "winter", "still winter after loading")

	game.delete_save()
	print("FAILED %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)
