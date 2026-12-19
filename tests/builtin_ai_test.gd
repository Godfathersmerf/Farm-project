## Checks the built-in AI end to end: F2 "built-in" -> download prompt -> download the
## engine and model -> game starts llama-server -> Juniper talks -> server stops.
## Needs a folder with a llama.cpp Linux build packed as *-bin-ubuntu-x64.tar.gz and any
## small GGUF named tiny.gguf, served by the fake release server:
##   python3 tests/fake_release_server.py 18090 /path/to/folder &
##   godot --headless --path . -s tests/builtin_ai_test.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _wait(cond: Callable, sec: float) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _run() -> void:
	var game = root.get_node("Game")
	game.delete_save()
	game.new_game()
	game.day = 3
	game.npc["met"] = true
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var b: BuiltInBackend = main.builtin
	var dir := OS.get_temp_dir().path_join("builtin_ai_test")
	OS.execute("rm", ["-rf", dir])
	b.search_paths = [dir.path_join("bundled")]
	b.install_dir = dir.path_join("installed")
	b.releases_api = "http://127.0.0.1:18090/releases"
	b.model_url = "http://127.0.0.1:18090/files/tiny.gguf"
	b.model_file = "tiny.gguf"
	b.max_tokens = 120
	check(not b.is_installed(), "nothing installed at first")

	# no internet -> install fails cleanly, nothing half-written
	b.releases_api = "http://127.0.0.1:1/releases"
	check(not await b.install() and b.last_error.contains("release list"), "offline download fails cleanly: " + b.last_error)
	b.releases_api = "http://127.0.0.1:18090/releases"

	# F2 to built-in asks before downloading
	main.ai_mode = "built-in"
	main._apply_ai(true)
	await process_frame
	check(main.hud.is_open() and main.hud._dlg_text.text.contains("one-time download"), "asks before downloading")
	main.hud.pick(0)
	check(await _wait(func(): return main.ai_ok, 120.0), "downloads, starts llama-server, reports ready")
	check(b.is_installed() and b.is_running(), "files installed and server running (pid %d)" % b.pid)
	print("status: ", main.hud.ai_status)

	# Juniper answers through the real server (a random tiny model writes nonsense,
	# but the JSON schema forces the reply shape)
	main.brain.reply_failed.connect(func(e): print("brain fallback reason: ", e.substr(0, 160)))
	var r: Dictionary = await main.brain.say("Hello Juniper!", main._ctx())
	print("reply: ", r)
	check(r.get("source", "") in ["model", "fallback"] and String(r.get("line", "")) != "", "brain gets a reply")
	var res: Dictionary = await b.chat([{"role": "user", "content": "hi"}], VillagerBrain.REPLY_SCHEMA)
	check(res["ok"], "server answers chat requests: " + String(res.get("error", "")))

	# switching away stops the server and frees memory
	main.ai_mode = "off"
	main._apply_ai(false)
	await _wait(func(): return OS.execute("pgrep", ["-f", "[b]uiltin_ai_test/.*llama-server"]) != 0, 10.0)
	check(not b.is_running() and OS.execute("pgrep", ["-f", "[b]uiltin_ai_test/.*llama-server"]) != 0, "F2 away from built-in stops the server")

	# second start uses the installed files, no prompt
	main.ai_mode = "built-in"
	main._apply_ai(false)
	check(await _wait(func(): return main.ai_ok, 60.0), "restarts from installed files without asking")
	var pid: int = b.pid

	# server dies mid-game -> scripted fallback, game keeps going
	OS.kill(pid)
	await _wait(func(): return not b.is_running(), 10.0)
	r = await main.brain.say("Still there?", main._ctx())
	check(r["source"] == "fallback", "falls back to scripted lines when the server dies")

	# a bundled copy next to the game is preferred over the download
	var bundled := dir.path_join("bundled")
	DirAccess.make_dir_recursive_absolute(bundled.path_join("models"))
	OS.execute("cp", ["-r", dir.path_join("installed/engine"), bundled.path_join("engine")])
	OS.execute("cp", [dir.path_join("installed/models/tiny.gguf"), bundled.path_join("models")])
	check(b.find_install().get("dir", "") == bundled, "bundled ai/ folder wins over downloaded one")

	main.queue_free()
	await process_frame
	await process_frame
	check(OS.execute("pgrep", ["-f", "[b]uiltin_ai_test/.*llama-server"]) != 0, "no server left after the game closes")
	game.delete_save()
	OS.execute("rm", ["-rf", dir])
	print("FAILED %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)
