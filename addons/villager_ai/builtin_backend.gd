## The model runs inside the game's own install: no Ollama, no terminal.
##
## The game starts its own copy of llama.cpp's `llama-server` in the background,
## talks to it on 127.0.0.1 (nothing leaves the PC), and stops it when the game closes.
## Chatting works exactly like OpenAICompatBackend, because this extends it.
##
## Where it looks for the AI files, first match wins:
##   1. <folder of the game .exe>/ai/      a copy you ship with the game (best for a gift)
##   2. <project folder>/ai/               when running from the Godot editor
##   3. user://ai/                         what the in-game download fills in
## Each of those holds:
##   llama-server(.exe) plus its .dll/.so/.dylib files   anywhere inside the folder
##   models/<model_file>                                  the model (a few GB)
##
## If nothing is found, call `await install()` to download both into user://ai/.
## Sizes and progress come through `progress` so the game can show them.
class_name BuiltInBackend
extends OpenAICompatBackend

## text = what is happening now; fraction = 0..1 for downloads, or -1 when unknown.
signal progress(text: String, fraction: float)

## The model. Gemma 4 E4B at 4-bit: good chat quality, runs on most PCs with 8 GB+ memory.
## For a weaker PC, point these at a smaller GGUF (e.g. a Gemma 4 E2B file).
@export var model_file: String = "gemma-4-E4B-it-Q4_0.gguf"
@export var model_url: String = "https://huggingface.co/ggml-org/gemma-4-E4B-it-GGUF/resolve/main/gemma-4-E4B-it-Q4_0.gguf"
@export var model_size_label: String = "4.6 GB"

## Where llama.cpp releases are listed. "latest" or a pinned tag such as "b8123".
@export var llama_release: String = "latest"
@export var releases_api: String = "https://api.github.com/repos/ggml-org/llama.cpp/releases"

## Where install() puts downloads. Also searched.
@export var install_dir: String = "user://ai"
## If set, only these folders are searched (tests use this).
@export var search_paths: PackedStringArray = []

## Server settings.
@export var context_size: int = 4096
## Layers on the graphics card. 99 = all of them; 0 = CPU only.
@export var gpu_layers: int = 99
@export var first_port: int = 39281
## Loading a 4.6 GB model from a slow disk can take a while the first time.
@export var startup_timeout_sec: float = 180.0

var pid := -1
var ai_dir := ""        # folder in use, once found
var installing := false
## The details of the last thing that went wrong, for a toast or the log.
var last_error := ""
var _starting := false


func describe() -> String:
	return "built-in model (%s)" % model_file


# ---------- finding files ----------

func search_dirs() -> PackedStringArray:
	var dirs: PackedStringArray = []
	if not search_paths.is_empty():
		for d in search_paths:
			dirs.append(ProjectSettings.globalize_path(d))
	else:
		if not OS.has_feature("editor"):
			dirs.append(OS.get_executable_path().get_base_dir().path_join("ai"))
		dirs.append(ProjectSettings.globalize_path("res://").path_join("ai"))
	var own := ProjectSettings.globalize_path(install_dir)
	if not dirs.has(own):
		dirs.append(own)
	return dirs


func server_names() -> PackedStringArray:
	if OS.get_name() == "Windows":
		return ["llama-server.exe"]
	return ["llama-server"]


## Returns { "dir", "server", "model" } for the first folder that has both, else {}.
func find_install() -> Dictionary:
	for d in search_dirs():
		var model := d.path_join("models").path_join(model_file)
		if not FileAccess.file_exists(model):
			continue
		var server := _find_file(d, server_names(), 4)
		if server != "":
			return {"dir": d, "server": server, "model": model}
	return {}


func is_installed() -> bool:
	return not find_install().is_empty()


## What a download would still need to fetch, for the confirm prompt.
func missing_parts() -> PackedStringArray:
	var out: PackedStringArray = []
	var has_server := false
	var has_model := false
	for dir in search_dirs():
		has_server = has_server or _find_file(dir, server_names(), 4) != ""
		has_model = has_model or FileAccess.file_exists(dir.path_join("models").path_join(model_file))
	if not has_model:
		out.append("the model (%s)" % model_size_label)
	if not has_server:
		out.append("the llama.cpp engine (about 30 to 200 MB)")
	return out


static func _find_file(dir: String, names: PackedStringArray, depth: int) -> String:
	var da := DirAccess.open(dir)
	if da == null:
		return ""
	for n in names:
		if da.file_exists(n):
			return dir.path_join(n)
	if depth <= 0:
		return ""
	for sub in da.get_directories():
		if sub == "models":
			continue
		var hit := _find_file(dir.path_join(sub), names, depth - 1)
		if hit != "":
			return hit
	return ""


# ---------- running the server ----------

func is_running() -> bool:
	if pid > 0 and not OS.is_process_running(pid):
		pid = -1  # it exited; forget it so we don't ask the OS again
	return pid > 0


## Starts the server if needed and waits until the model is loaded. Call with `await`.
func start() -> bool:
	if is_running():
		return await _healthy()
	if _starting:
		while _starting:
			await get_tree().process_frame
		return is_running()
	_starting = true
	var ok := await _start()
	_starting = false
	return ok


func _start() -> bool:
	var inst := find_install()
	if inst.is_empty():
		_fail("not installed", "AI files not found in: " + ", ".join(search_dirs()))
		return false
	ai_dir = inst["dir"]
	var bin_dir: String = String(inst["server"]).get_base_dir()
	if OS.get_name() == "Linux":
		OS.execute("chmod", ["+x", inst["server"]])
		OS.set_environment("LD_LIBRARY_PATH", bin_dir + ":" + OS.get_environment("LD_LIBRARY_PATH"))
	elif OS.get_name() == "macOS":
		OS.execute("chmod", ["+x", inst["server"]])
		OS.set_environment("DYLD_LIBRARY_PATH", bin_dir)
	var port := _free_port()
	base_url = "http://127.0.0.1:%d" % port
	model = ""
	var args := [
		"-m", inst["model"],
		"--host", "127.0.0.1",
		"--port", str(port),
		"-c", str(context_size),
		"-ngl", str(gpu_layers),
		"--jinja",
		"--log-file", ProjectSettings.globalize_path("user://ai_server.log"),
	]
	pid = OS.create_process(inst["server"], args, false)
	if pid <= 0:
		_fail("engine failed", "could not start " + String(inst["server"]))
		pid = -1
		return false
	progress.emit("starting model...", -1.0)
	var deadline := Time.get_ticks_msec() + int(startup_timeout_sec * 1000)
	while Time.get_ticks_msec() < deadline:
		if not is_running():
			_fail("model failed", "the model stopped while loading; see " + ProjectSettings.globalize_path("user://ai_server.log"))
			return false
		if await _healthy():
			progress.emit("model ready", 1.0)
			return true
		await get_tree().create_timer(0.5).timeout
	_fail("model too slow", "the model took longer than %d s to load" % int(startup_timeout_sec))
	stop()
	return false


func _healthy() -> bool:
	var old := timeout_sec
	timeout_sec = 3.0
	var res := await _request(HTTPClient.METHOD_GET, "/health", "")
	timeout_sec = old
	return res["ok"]


## Health check used by the game: starts the server on first use.
func check_health() -> bool:
	return await start()


func chat(messages: Array, json_schema: Dictionary = {}) -> Dictionary:
	if not is_running():
		return {"ok": false, "text": "", "error": "built-in model is not running"}
	return await super.chat(messages, json_schema)


func stop() -> void:
	if is_running():
		OS.kill(pid)  # Godot also reaps it, so no zombie is left
	pid = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_WM_CLOSE_REQUEST:
		stop()


func _fail(short: String, detail: String) -> void:
	last_error = detail
	push_warning("BuiltInBackend: " + detail)
	progress.emit(short, -1.0)


func _free_port() -> int:
	for p in range(first_port, first_port + 50):
		var s := TCPServer.new()
		if s.listen(p, "127.0.0.1") == OK:
			s.stop()
			return p
	return first_port


# ---------- one-time download into user://ai ----------

## Downloads whatever is missing. Call with `await`. Returns true when ready to start().
func install() -> bool:
	if installing:
		return false
	installing = true
	var ok := await _install()
	installing = false
	return ok


func _install() -> bool:
	var root := ProjectSettings.globalize_path(install_dir)
	DirAccess.make_dir_recursive_absolute(root.path_join("models"))
	var need_server := true
	var need_model := true
	for d in search_dirs():
		if _find_file(d, server_names(), 4) != "":
			need_server = false
		if FileAccess.file_exists(d.path_join("models").path_join(model_file)):
			need_model = false
	if need_server and not await _install_server(root):
		return false
	if need_model:
		var dest := root.path_join("models").path_join(model_file)
		if not await _download(model_url, dest, "downloading model"):
			return false
	progress.emit("download done", 1.0)
	return is_installed()


## Which llama.cpp download fits this PC. Vulkan builds use any recent graphics card
## (NVIDIA, AMD or Intel) and fall back to the CPU when there is none.
func asset_patterns() -> PackedStringArray:
	var arm := Engine.get_architecture_name().begins_with("arm")
	match OS.get_name():
		"Windows":
			return ["bin-win-cpu-arm64.zip"] if arm else ["bin-win-vulkan-x64.zip", "bin-win-cpu-x64.zip"]
		"macOS":
			return ["bin-macos-arm64.tar.gz", "bin-macos-arm64.zip"] if arm else ["bin-macos-x64.tar.gz", "bin-macos-x64.zip"]
		_:
			return ["bin-ubuntu-vulkan-x64.tar.gz", "bin-ubuntu-x64.tar.gz", "bin-ubuntu-x64.zip"]


func _install_server(root: String) -> bool:
	progress.emit("finding engine...", -1.0)
	var path := "/latest" if llama_release == "latest" else "/tags/" + llama_release
	var res := await _get_absolute(releases_api.trim_suffix("/") + path)
	if not res["ok"]:
		_fail("download failed", "could not reach the llama.cpp release list: " + String(res["error"]))
		return false
	var rel = JSON.parse_string(res["text"])
	if typeof(rel) != TYPE_DICTIONARY:
		_fail("download failed", "unexpected reply from the llama.cpp release list")
		return false
	var url := ""
	var name := ""
	for pat in asset_patterns():
		for a in rel.get("assets", []):
			if String(a.get("name", "")).ends_with(pat):
				url = a["browser_download_url"]
				name = a["name"]
				break
		if url != "":
			break
	if url == "":
		_fail("download failed", "no llama.cpp download for this PC in release %s" % rel.get("tag_name", "?"))
		return false
	var archive := root.path_join(name)
	if not await _download(url, archive, "downloading engine"):
		return false
	progress.emit("unpacking engine...", -1.0)
	var dest := root.path_join("engine")
	DirAccess.make_dir_recursive_absolute(dest)
	# `tar` ships with Windows 10+, macOS and Linux, and reads both .zip and .tar.gz.
	var out := []
	var code := OS.execute("tar", ["-xf", archive, "-C", dest], out, true)
	DirAccess.remove_absolute(archive)
	if code != 0 or _find_file(dest, server_names(), 4) == "":
		_fail("download failed", "could not unpack the engine: " + "".join(out).substr(0, 200))
		return false
	return true


func _get_absolute(url: String) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 30.0
	add_child(http)
	var err := http.request(url, ["User-Agent: CozyFarmGame", "Accept: application/vnd.github+json"])
	if err != OK:
		http.queue_free()
		return {"ok": false, "text": "", "error": "error %d" % err}
	var r: Array = await http.request_completed
	http.queue_free()
	var text: String = (r[3] as PackedByteArray).get_string_from_utf8()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] < 200 or r[1] >= 300:
		return {"ok": false, "text": text, "error": "result %d, HTTP %d" % [r[0], r[1]]}
	return {"ok": true, "text": text, "error": ""}


## Downloads to dest + ".part", then renames, so a cut-off download is never mistaken for a full one.
func _download(url: String, dest: String, label: String) -> bool:
	var part := dest + ".part"
	var http := HTTPRequest.new()
	http.download_file = part
	http.download_chunk_size = 1 << 20
	http.use_threads = true
	http.timeout = 0.0
	add_child(http)
	var done := []
	http.request_completed.connect(func(a, b, c, d): done.append([a, b]))
	var err := http.request(url, ["User-Agent: CozyFarmGame"])
	if err != OK:
		http.queue_free()
		_fail("download failed", "could not start download of %s (error %d)" % [url, err])
		return false
	while done.is_empty():
		var total := http.get_body_size()
		var got := http.get_downloaded_bytes()
		var frac := float(got) / total if total > 0 else -1.0
		progress.emit("%s %s" % [label, ("%d%%" % int(frac * 100)) if frac >= 0 else "%d MB" % (got >> 20)], frac)
		await get_tree().create_timer(0.25).timeout
	http.queue_free()
	var result: int = done[0][0]
	var code: int = done[0][1]
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		DirAccess.remove_absolute(part)
		_fail("download failed", "download of %s failed (result %d, HTTP %d)" % [url, result, code])
		return false
	if FileAccess.file_exists(dest):
		DirAccess.remove_absolute(dest)
	DirAccess.rename_absolute(part, dest)
	return true
