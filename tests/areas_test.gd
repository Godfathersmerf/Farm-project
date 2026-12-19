## Headless checks of the map areas: walking between the farm and Willowbrook Square,
## the follow camera, town objects, and villagers crossing between areas.
##   godot --headless --path . -s tests/areas_test.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _sim(main, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		main.folk._process(0.1)
		for id in main.folk.walkers:
			main.folk.walkers[id]._process(0.1)
		t += 0.1


func _run() -> void:
	var game = root.get_node("Game")
	game.delete_save()
	game.new_game()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)
	var world = main.world
	var p = main.player
	var view: Vector2 = main.get_viewport_rect().size

	# every map row is the same width, and each exit leads to a walkable tile next to the other side's exit
	for a in Areas.MAPS:
		var w: int = Areas.size_of(a).x
		var even := true
		for row in Areas.MAPS[a]:
			even = even and String(row).length() == w
		check(even, "%s map rows are all %d wide" % [a, w])
		for c in Areas.EXITS[a]:
			var e: Array = Areas.EXITS[a][c]
			check("EMUL".contains(Areas.ground(a, c)), "%s exit %s is an exit tile (E, cave mouth or ladder)" % [a, c])
			check(not world.SOLID.contains(Areas.tile(e[0], e[1])), "%s exit arrives on a walkable %s tile" % [a, e[0]])
	check(world.pixel_size().x * main.SCALE > view.x and world.pixel_size().y * main.SCALE > view.y, "the farm is bigger than the screen")

	# the camera follows the player and stops at the map edge
	p.place(Vector2i(3, 4))
	await _frames(2)
	check(main.camera.position == Vector2.ZERO, "camera rests at the top-left corner near the farmhouse (%s)" % main.camera.position)
	p.place(Vector2i(25, 12))
	await _frames(2)
	check(main.camera.position.x > 0 and main.camera.position.y > 0, "camera scrolls to follow the player east (%s)" % main.camera.position)
	var max_cam: Vector2 = world.pixel_size() * main.SCALE - view
	p.place(Vector2i(30, 20))
	await _frames(2)
	check(main.camera.position.x <= max_cam.x and main.camera.position.y <= max_cam.y, "camera never shows past the map edge")

	# walk east along the path onto the exit: fade, then Willowbrook Square
	p.place(Vector2i(29, 7), "right")
	p.try_move("right", world.is_blocked)
	await _frames(1)
	p.try_move("right", world.is_blocked)
	for i in 120:
		await process_frame
		if world.area == "town" and not main._switching:
			break
	check(world.area == "town", "walking onto the east exit goes to town")
	check(p.tile == Vector2i(1, 17), "arrive at the town's west gate (%s)" % p.tile)
	check(world.tile(Vector2i(24, 17)) == "o" and world.is_blocked(Vector2i(24, 17)), "the fountain is solid")
	check(not world.is_blocked(Vector2i(24, 2)), "the path under the forest arch is walkable")
	check(world.is_blocked(Vector2i(23, 3)), "the arch's posts are solid")

	# fill the can at the fountain
	game.water = 0
	game.sel = 1
	p.place(Vector2i(24, 19), "up")
	main.act()
	check(game.water == game.max_water, "the fountain fills the watering can")
	p.place(Vector2i(14, 11), "up")
	main.act()
	check(not main.hud.is_open(), "the bakery door just shows a note")
	p.place(Vector2i(33, 11), "up")
	main.act()
	check(main.hud.is_open(), "the notice board opens")
	main.hud.close_dialog()

	# villagers: Mira's bread cart is in the square from 11; she walks over from the farm
	game.minute = 10 * 60 + 50
	main.folk.reset_positions()
	check(main.folk.areas["mira"] == "farm" and not main.folk.walkers["mira"].visible, "Mira starts the morning on the farm, out of sight")
	game.minute = 11 * 60
	_sim(main, 60.0)
	check(main.folk.areas["mira"] == "town", "Mira crossed to town at 11")
	check(main.folk._in_spot(main.folk.walkers["mira"].tile, "square"), "Mira reached the square (at %s)" % main.folk.walkers["mira"].tile)
	check(main.folk.walkers["mira"].visible, "Mira shows up in town")
	check(main.folk.villager_at(main.folk.walkers["mira"].tile) == "mira", "you can talk to Mira in town")
	check(main.folk.villager_at(Vector2i(15, 3)) == "", "farm villagers can't be reached from town")
	check(not main.juniper.visible, "Juniper stays at her stall on the farm")

	# back to the farm through the west gate
	p.place(Vector2i(1, 17), "left")
	p.try_move("left", world.is_blocked)
	for i in 120:
		await process_frame
		if world.area == "farm" and not main._switching:
			break
	check(world.area == "farm" and p.tile == Vector2i(30, 7), "the west gate leads back to the farm (%s)" % p.tile)
	check(not main.folk.walkers["mira"].visible, "Mira is out of sight from the farm")

	# sleeping always wakes you on the farm
	main.go_to_area("town", Vector2i(1, 17))
	game.end_day(false)
	await _frames(2)
	check(world.area == "farm" and p.tile == Vector2i(3, 4), "you wake up at home")

	print("\n%s (%d failed)" % ["ALL PASSED" if fails == 0 else "SOME FAILED", fails])
	game.delete_save()
	quit(1 if fails > 0 else 0)
