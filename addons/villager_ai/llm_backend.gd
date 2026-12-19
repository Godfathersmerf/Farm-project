## Base class for anything that can turn chat messages into text.
## Swap implementations without touching game code:
##   OpenAICompatBackend  -> llama.cpp llama-server or Ollama on this PC
##   MockBackend          -> canned replies, no model needed
##   BuiltInBackend       -> the game starts its own llama-server (no install)
class_name LlmBackend
extends Node


## messages: Array of { "role": "system"|"user"|"assistant", "content": String }
## json_schema: the shape the reply must follow (may be ignored by simple backends)
## Returns { "ok": bool, "text": String, "error": String }. Call with `await`.
func chat(_messages: Array, _json_schema: Dictionary = {}) -> Dictionary:
	return {"ok": false, "text": "", "error": "chat() not implemented"}


## Optional: quick check the backend is reachable. Call with `await`.
func check_health() -> bool:
	return true


func describe() -> String:
	return "base"
