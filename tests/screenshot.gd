## Saves a screenshot of the running game, to check how things look.
##   xvfb-run -a godot --path . --resolution 960x672 -s tests/screenshot.gd -- out.png [day]
##   ... -- out.png 1 town 24 20     (day, then an area and the tile to stand on)
## Needs a display (xvfb-run on Linux). Starts a fresh game; [day] jumps the calendar (e.g. 22 = winter).
extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://screenshot.png"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 5:
		await process_frame
	var g = root.get_node("Game")
	g.delete_save()
	g.new_game()
	if args.size() > 1:
		g.day = int(args[1])
		g.rebuild_slots()
	g.changed.emit()
	if args.size() > 4:
		var main = current_scene
		main.hud.close_dialog()
		main.go_to_area(args[2], Vector2i(int(args[3]), int(args[4])))
	for i in 30:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out)
	print("saved ", out)
	quit()
