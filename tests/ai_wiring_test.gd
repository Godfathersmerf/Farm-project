## Checks Juniper's AI wiring against the fake model server:
##   python3 tests/fake_llm_server.py 18080 &
##   godot --headless --path . -s tests/ai_wiring_test.gd
extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = root.get_node("Game")
	game.delete_save()
	game.new_game()
	game.day = 3
	game.npc["met"] = true
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.ai_mode = "llama-server"
	main.backend.base_url = "http://127.0.0.1:18080"
	main.ai_ok = await main.backend.check_health()
	print("connected: ", main.ai_ok)
	main._wander = 999.0
	main.juniper.place(Vector2i(16, 6))
	main.player.place(Vector2i(15, 6), "right")
	await process_frame
	main.act()
	for i in 100:
		await process_frame
		if main.hud._dlg_text.text.contains("I remember"):
			break
	var ok: bool = main.hud._dlg_text.text.contains("I remember")
	print("model line shown: ", ok, "  -> ", main.hud._dlg_text.text)
	main._on_player_said("Do you like rain?")
	for i in 100:
		await process_frame
		if not main.brain.busy:
			break
	print("typed reply: ", main.hud._dlg_text.text)
	main.backend.base_url = "http://127.0.0.1:1"
	game.npc["quest"] = "done"
	main._on_chat()
	for i in 200:
		await process_frame
		if not main.brain.busy and not main.hud._thinking.visible:
			break
	print("fallback when server dies: ", main.hud._dlg_text.text)
	game.delete_save()
	quit(0 if ok else 1)
