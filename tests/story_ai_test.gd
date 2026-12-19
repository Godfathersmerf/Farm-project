## The story director over real HTTP, against the fake model server:
##   python3 tests/fake_llm_server.py 18080 &
##   godot --headless --path . -s tests/story_ai_test.gd
extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _wait_story(story) -> void:
	for i in 300:
		await process_frame
		if not story.busy:
			break
	await process_frame


func _run() -> void:
	var game = root.get_node("Game")
	var story = root.get_node("Story")
	game.delete_save()
	game.new_game()
	game.day = 4
	game.npc["met"] = true
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.backend.base_url = "http://127.0.0.1:18080"
	main._use_backend(main.backend)
	main.ai_ok = await main.backend.check_health()
	print("connected: ", main.ai_ok)

	main.play_story_beat()
	await _wait_story(story)
	var ok1: bool = main.hud._dlg_text.text.begins_with("Fake director text")
	print("beat written by the model: ", ok1, "  -> ", main.hud._dlg_title.text, ": ", main.hud._dlg_text.text)
	main.hud.pick(0)
	main.hud.pick(0)

	main.backend.base_url = "http://127.0.0.1:1"  # server gone
	game.day = 5
	game.rain = true  # so the umbrella beat is allowed
	story.streak = 0
	main.play_story_beat()
	await _wait_story(story)
	var ok2: bool = main.hud.is_open() and not main.hud._dlg_text.text.begins_with("Fake director text") and main.hud._dlg_text.text != ""
	print("fallback beat when the server is gone: ", ok2, "  -> ", main.hud._dlg_title.text, ": ", main.hud._dlg_text.text)
	game.delete_save()
	quit(0 if ok1 and ok2 else 1)
