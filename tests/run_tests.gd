## Headless checks of the core loop:
##   godot --headless --path . -s tests/run_tests.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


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

	# till, plant, water
	p.place(Vector2i(6, 6), "down")
	game.sel = 0
	main.act()
	check(game.field.has("6,7"), "hoe tills the field")
	check(game.energy == 98, "tilling costs 2 energy")
	game.sel = main._slot_index("radish_seed")
	main.act()
	check(game.field["6,7"]["crop"] == "radish", "radish planted")
	game.sel = 1
	main.act()
	check(game.field["6,7"]["water"], "watered")

	# three nights, watering each day
	for i in 3:
		game.end_day(false)
		hud.close_dialog()
		p.place(Vector2i(6, 6), "down")
		if not game.crop_ready(game.field["6,7"]):
			main.act()
	check(game.crop_ready(game.field["6,7"]), "radish ripe after 3 watered nights")
	main.act()
	check(game.inv["radish"] == 1, "harvested a radish")

	# unwatered crop does not grow
	game.sel = main._slot_index("radish_seed")
	main.act()
	game.field["6,7"]["water"] = false  # a rainy morning would have pre-watered it
	game.end_day(false)
	hud.close_dialog()
	p.place(Vector2i(6, 6), "down")
	check(int(game.field["6,7"]["age"]) == 0, "dry crop does not grow")

	# ship and get paid
	p.place(Vector2i(8, 3), "up")
	main.act()
	check(game.bin["radish"] == 1, "radish in the bin")
	var g0: int = game.gold
	game.end_day(false)
	hud.close_dialog()
	check(game.gold == g0 + 40, "paid 40g overnight")

	# shop
	game.minute = 600
	p.place(Vector2i(15, 3), "up")
	main.act()
	check(hud.is_open(), "shop opens")
	hud.pick(2)
	check(game.inv["carrot_seed"] == 1, "bought a carrot seed")
	hud.pick_escape()
	check(not hud.is_open(), "shop closes")

	# Juniper
	main.juniper.place(Vector2i(16, 6))
	p.place(Vector2i(15, 6), "right")
	await process_frame
	main.act()
	check(hud.is_open() and game.npc["met"], "talking to Juniper opens dialog")
	check(hud._dlg_text.text.contains("Juniper"), "intro line")
	hud.pick(0)  # Chat -> quest offer (day >= 2)
	check(hud._dlg_text.text.contains("carrot"), "quest offered")
	hud.pick(0)
	check(game.npc["quest"] == "active", "quest accepted")
	check(game.juniper_memory.facts.size() >= 2, "facts reach the AI memory")
	game.inv["carrot"] = 3
	hud.pick(hud.choice_count() - 1)
	main.act()
	hud.pick(1)  # hand over
	check(game.npc["quest"] == "done" and game.gold >= 150, "quest completed")

	# gift
	game.inv["pumpkin"] = 1
	var f0: int = game.juniper_memory.friendship
	hud.pick_escape()
	main.act()
	for i in hud.choice_count():
		if hud._choices[i]["label"] == "Give a gift":
			hud.pick(i)
			break
	hud.pick(0)
	check(game.juniper_memory.friendship == f0 + 16, "loved gift +16 friendship")
	hud.pick_escape()

	# pass out
	var d0: int = game.day
	game.minute = 26 * 60 - 10
	game._clock = 3.99
	game._process(0.02)
	check(game.day == d0 + 1 and game.energy == 60, "passing out ends the day at 60 energy")
	hud.close_dialog()

	# save / load
	game.save_game()
	var day_saved: int = game.day
	game.new_game()
	check(game.load_game() and game.day == day_saved and game.npc["quest"] == "done", "save and load")

	# tap-to-walk path
	var path: Array = main.world.find_path(Vector2i(3, 4), Vector2i(8, 9), true)
	check(path.size() > 0, "path into the fenced field")

	game.delete_save()
	print("FAILED %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)
