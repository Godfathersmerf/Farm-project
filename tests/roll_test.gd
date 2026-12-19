## Headless checks of the chibi sprite sheets and the dodge roll: sheet layout, sprite
## placement over the feet, roll distance and direction, walls, cooldown, the Shift key,
## the touch Roll button, and that rolling is blocked while a dialog is open.
##   godot --headless --path . -s tests/roll_test.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _roll_out(p, bl: Callable) -> int:
	var n := 0
	while p.is_rolling() and n < 200:
		p.roll_step(1.0 / 60.0, bl)
		n += 1
	return n


func _cool(p) -> void:
	for i in 30:
		p._process(1.0 / 60.0)


func _key(main, k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	main._unhandled_input(ev)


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

	# sheets: every character is 4x5 frames of 24x24
	var sheets := ["res://art/player/player_walk.png", "res://art/npcs/juniper_walk.png"]
	for id in Cast.FOLK:
		sheets.append(Cast.FOLK[id]["sheet"])
	for path in sheets:
		var t: Texture2D = load(path)
		check(t.get_width() == 96 and t.get_height() == 120, "%s is a 96x120 chibi sheet" % path.get_file())
	check(p.hframes == 4 and p.vframes == 5, "the player sheet has 4 columns and 5 rows (roll row)")
	p.place(Vector2i(24, 16))
	check(p.position == Vector2(24 * 16 - 4, 16 * 16 - 8), "the 24x24 frame sits centred over the feet tile (%s)" % p.position)

	# a roll to the right in the open meadow
	p.place(Vector2i(22, 16))
	check(p.roll(Vector2(1, 0)), "a roll starts")
	check(p.is_rolling() and p.frame >= 16, "rolling shows the roll row (frame %d)" % p.frame)
	var start := p.px
	_roll_out(p, bl)
	var dist := p.px.x - start.x
	check(dist > 48.0 and dist < 80.0 and p.px.y == start.y, "a roll covers about 4 tiles (%.1f px)" % dist)
	check(not p.is_rolling() and p.frame < 16, "the roll ends and walking frames come back")
	check(not p.can_roll(), "a short cooldown follows a roll")
	_cool(p)
	check(p.can_roll(), "the cooldown wears off")

	# no direction held: roll the way you face; left rolls are mirrored
	p.place(Vector2i(26, 16), "left")
	p.roll(Vector2.ZERO)
	check(p.flip_h, "a left roll flips the tumble")
	start = p.px
	_roll_out(p, bl)
	check(p.px.x < start.x - 40.0, "with no direction held you roll the way you face")
	_cool(p)
	check(not p.flip_h, "walking frames are not flipped afterwards")

	# walls stop the roll: roll west into the farm's tree border
	p.place(Vector2i(2, 15), "left")
	p.roll(Vector2(-1, 0))
	_roll_out(p, bl)
	check(not bl.call(p.tile) and p.px.x >= 16.0 - 3.0, "you can't roll through the trees (%s)" % p.px)
	_cool(p)

	# the keyboard: Shift rolls through main.dodge(); the game moves it each frame
	main.go_to_area("farm", Vector2i(22, 16), "right")
	_cool(p)
	_key(main, KEY_SHIFT)
	check(p.is_rolling(), "Shift starts a roll")
	start = p.px
	for i in 30:
		await process_frame
	check(not p.is_rolling() and p.px.x > start.x + 30.0, "the game carries the roll forward (%s -> %s)" % [start, p.px])

	# no rolling while a dialog is open
	_cool(p)
	main.hud.show_dialog({"title": "Test", "text": "hi", "choices": [{"label": "OK", "fn": func(): pass}]})
	check(not main.dodge(), "no roll while a dialog is open")
	main.hud.pick(0)
	for i in 2:
		await process_frame

	# touch: the Roll button sends Shift
	var tc := TouchControls.new()
	root.add_child(tc)
	await process_frame
	var found := false
	for b in tc._buttons:
		if b[1] == KEY_SHIFT:
			found = true
	check(found, "the touch controls have a Roll button on Shift")
	tc.queue_free()

	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
