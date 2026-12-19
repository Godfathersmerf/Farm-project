## Headless checks of free 8-direction walking: diagonals, speed, sliding along walls,
## squeezing through gaps, facing, and the touch D-pad's diagonals.
##   godot --headless --path . -s tests/movement_test.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _walk(p, v: Vector2, seconds: float, blocked: Callable) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		p.move_free(v, 1.0 / 60.0, blocked)
		t += 1.0 / 60.0


func _run() -> void:
	var game = root.get_node("Game")
	game.delete_save()
	game.new_game()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 2:
		await process_frame
	var world = main.world
	var p: Walker = main.player
	var bl: Callable = world.is_blocked

	# open meadow east of the pond
	p.place(Vector2i(24, 16))
	_walk(p, Vector2(1, 0), 0.3, bl)
	check(absf(p.px.x - (24 * 16 + 32)) < 0.6 and p.px.y == 16 * 16, "walking right covers two tiles in 0.3 s (%s)" % p.px)
	p.place(Vector2i(20, 15))
	_walk(p, Vector2(1, 1), 0.3, bl)
	var moved := p.px - Vector2(20 * 16, 15 * 16)
	check(moved.x > 10 and moved.y > 10 and absf(moved.x - moved.y) < 0.01, "holding right+down walks diagonally (%s)" % moved)
	check(absf(moved.length() - 32.0) < 0.6, "diagonals are not faster than straight lines (%.1f px)" % moved.length())
	check(p.px != p.px.round(), "the player can stand between tiles (%s)" % p.px)
	check(p.tile == Vector2i(21, 17), "tile follows the feet (%s)" % p.tile)

	# facing: diagonal keeps a matching facing, otherwise faces sideways
	p.place(Vector2i(24, 16), "up")
	p.move_free(Vector2(1, -1), 1.0 / 60.0, bl)
	check(p.dir == "up", "up+right while facing up keeps facing up")
	p.place(Vector2i(24, 16), "down")
	p.move_free(Vector2(1, -1), 1.0 / 60.0, bl)
	check(p.dir == "right", "up+right while facing down turns right")
	check(p.facing_tile() == p.tile + Vector2i.RIGHT, "the facing tile is next to the feet")

	# sliding: walk diagonally into the west wall of trees and keep moving down it
	p.place(Vector2i(1, 15))
	_walk(p, Vector2(-1, 1), 0.5, bl)
	check(p.px.x >= 16 - Walker.FEET.position.x - 0.01 and p.px.x < 16, "stops at the tree wall (x %.1f)" % p.px.x)
	check(p.px.y > 15 * 16 + 20, "slides down along the wall (y %.1f)" % p.px.y)
	check(not world.is_blocked(p.tile), "never ends up inside a solid tile")

	# straight into a wall: no movement into it
	p.place(Vector2i(1, 15))
	_walk(p, Vector2(-1, 0), 0.5, bl)
	check(p.tile == Vector2i(1, 15), "can't walk through trees")

	# the fence gap at column 6: walking up while 5 px off-centre still gets through
	p.place(Vector2i(6, 6))
	p.px.x += 5.0
	_walk(p, Vector2(0, -1), 0.6, bl)
	check(p.tile.y <= 4, "squeezes through the gap in the fence (at %s)" % p.tile)
	p.place(Vector2i(4, 6))
	_walk(p, Vector2(0, -1), 0.6, bl)
	check(p.tile == Vector2i(4, 6), "the fence itself blocks (at %s)" % p.tile)

	# a villager stepping into a tile you half stand on can't trap you
	p.place(Vector2i(24, 16))
	p.px.x += 8.0
	world.blockers = {Vector2i(25, 16): true}
	_walk(p, Vector2(-1, 0), 0.3, bl)
	check(p.px.x < 24 * 16, "you can walk away from a villager next to you")
	world.blockers = {}

	# keyboard: two held keys make a diagonal in main
	Input.action_release("ui_up")
	var e := InputEventKey.new()
	for k in [KEY_W, KEY_D]:
		e = InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = true
		Input.parse_input_event(e)
	Input.flush_buffered_events()
	check(main._held_vec() == Vector2(1, -1), "W + D held is up-right (%s)" % main._held_vec())
	for k in [KEY_W, KEY_D]:
		e = InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = false
		Input.parse_input_event(e)
	Input.flush_buffered_events()

	# touch D-pad: a touch between up and right holds W and D; sliding changes it; lifting releases
	var tc := TouchControls.new()
	tc.main = main
	main.add_child(tc)
	await process_frame
	await process_frame
	var r: Rect2 = tc._pad.get_global_rect()
	var mid := r.get_center()
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = true
	t.position = mid + Vector2(1, -1).normalized() * r.size.x * 0.4
	tc._input(t)
	Input.flush_buffered_events()
	var held: Array = tc.held_keys()
	held.sort()
	check(held == [KEY_D, KEY_W], "touching the pad's up-right holds W and D (%s)" % [held])
	check(main._held_vec() == Vector2(1, -1), "and the player walks up-right")
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = mid + Vector2(0, 1) * r.size.x * 0.4
	tc._input(d)
	Input.flush_buffered_events()
	check(tc.held_keys() == [KEY_S], "sliding the thumb down switches to S (%s)" % [tc.held_keys()])
	var b := InputEventScreenTouch.new()  # a second finger on Use while walking
	b.index = 1
	b.pressed = true
	var use: Control = tc._buttons[0][0]
	b.position = use.get_global_rect().get_center()
	tc._input(b)
	check(tc._buttons[0][2] == 1, "the Use button takes a second finger while the pad is held")
	b.pressed = false
	tc._input(b)
	t.pressed = false
	tc._input(t)
	Input.flush_buffered_events()
	check(tc.held_keys().is_empty() and main._held_vec() == Vector2.ZERO, "lifting the thumb lets go of every key")

	# the ground is painted with soft edges: a pixel just outside a path tile can be path-coloured
	var img: Image = world._ground.texture.get_image()
	check(img.get_size() == Vector2i(world.pixel_size()), "the painted ground covers the whole area")

	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
