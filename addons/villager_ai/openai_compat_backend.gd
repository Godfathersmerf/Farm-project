## Talks to a local model server over the OpenAI-style /v1/chat/completions API.
## Works with:
##   llama.cpp `llama-server`  base_url = http://127.0.0.1:8080   (model can stay "")
##   Ollama                    base_url = http://127.0.0.1:11434  (model = e.g. "gemma4:e4b")
## Everything stays on this computer; nothing is sent to the internet.
class_name OpenAICompatBackend
extends LlmBackend

@export var base_url: String = "http://127.0.0.1:8080"
@export var model: String = ""
@export var temperature: float = 0.8
@export var max_tokens: int = 200
@export var timeout_sec: float = 60.0
## Ask "thinking" models (Qwen3.x etc.) to skip reasoning, so replies come fast.
@export var disable_thinking: bool = true


func describe() -> String:
	return "local server %s%s" % [base_url, (" (" + model + ")") if model != "" else ""]


func chat(messages: Array, json_schema: Dictionary = {}) -> Dictionary:
	var body := {
		"messages": messages,
		"temperature": temperature,
		"max_tokens": max_tokens,
		"stream": false,
	}
	if model != "":
		body["model"] = model
	if not json_schema.is_empty():
		body["response_format"] = {
			"type": "json_schema",
			"json_schema": {"name": "villager_reply", "strict": true, "schema": json_schema},
		}
	if disable_thinking:
		body["chat_template_kwargs"] = {"enable_thinking": false}  # llama-server
		body["think"] = false  # Ollama (ignored elsewhere)

	var res := await _request(HTTPClient.METHOD_POST, "/v1/chat/completions", JSON.stringify(body))
	if not res["ok"]:
		return res
	var data = JSON.parse_string(res["text"])
	if typeof(data) != TYPE_DICTIONARY or not data.has("choices") or data["choices"].is_empty():
		return {"ok": false, "text": "", "error": "unexpected reply: " + String(res["text"]).substr(0, 200)}
	var content = data["choices"][0].get("message", {}).get("content", "")
	if content == null:
		content = ""
	return {"ok": true, "text": String(content), "error": ""}


func check_health() -> bool:
	var res := await _request(HTTPClient.METHOD_GET, "/v1/models", "")
	return res["ok"]


func _request(method: int, path: String, body: String) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout_sec
	add_child(http)
	var url := base_url.trim_suffix("/") + path
	var err := http.request(url, ["Content-Type: application/json"], method, body)
	if err != OK:
		http.queue_free()
		return {"ok": false, "text": "", "error": "could not start request to %s (error %d)" % [url, err]}
	var r: Array = await http.request_completed  # [result, code, headers, body]
	http.queue_free()
	var result: int = r[0]
	var code: int = r[1]
	var text: String = (r[3] as PackedByteArray).get_string_from_utf8()
	if result != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "text": "", "error": "no answer from %s (is the model server running?) result=%d" % [url, result]}
	if code < 200 or code >= 300:
		return {"ok": false, "text": text, "error": "HTTP %d from %s: %s" % [code, url, text.substr(0, 200)]}
	return {"ok": true, "text": text, "error": ""}
