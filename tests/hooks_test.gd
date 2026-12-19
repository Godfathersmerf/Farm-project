extends SceneTree
var fails := 0
func check(c: bool, w: String) -> void:
	print(("PASS  " if c else "FAIL  ") + w)
	if not c: fails += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var game = root.get_node("Game")
	game.delete_save()
	game.new_game()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var got := []
	game.event.connect(func(n, d): got.append(n))
	main.go_to_area("town", Vector2i(2, 17))
	check(got.has("area_entered"), "area_entered fires")
	game.inv["radish"] = 2
	game.bin["radish"] = 2
	game.end_day(false)
	check(got.has("shipped") and got.has("day_started"), "shipped and day_started fire")
	var H = load("res://scripts/hooks.gd")
	check(H.script_of("no_such_system") == null, "missing system file is skipped")
	H.state("cooking")["x"] = 1
	game.save_game()
	game.new_game()
	check(game.ext.is_empty(), "new game clears ext")
	game.load_game()
	check(int(game.ext.get("cooking", {}).get("x", 0)) == 1, "ext saves and loads")
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit()
