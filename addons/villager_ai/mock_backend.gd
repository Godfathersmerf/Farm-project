## Pretend model for testing the game without a model installed.
## It reads the last user message and the facts in the system prompt and
## answers with simple canned JSON, so the whole pipeline is exercised.
class_name MockBackend
extends LlmBackend

@export var fake_delay_sec: float = 0.3


func describe() -> String:
	return "mock (no model)"


func chat(messages: Array, _json_schema: Dictionary = {}) -> Dictionary:
	if fake_delay_sec > 0.0 and is_inside_tree():
		await get_tree().create_timer(fake_delay_sec).timeout
	var system: String = messages[0]["content"] if messages.size() > 0 else ""
	var last: String = String(messages[-1]["content"]).to_lower() if messages.size() > 0 else ""
	var reply := {"line": "Mm, is that so? Tell me more.", "mood": "neutral", "remember": ""}
	if last.contains("[event]") and last.contains("gift"):
		if last.contains("loves"):
			reply = {"line": "For me? Oh, this is perfect. Thank you!", "mood": "excited", "remember": ""}
		elif last.contains("dislikes"):
			reply = {"line": "Oh. Um. Thank you, I suppose.", "mood": "annoyed", "remember": ""}
		else:
			reply = {"line": "How thoughtful, thank you.", "mood": "happy", "remember": ""}
	elif last.contains("[event]"):
		reply = {"line": "Good to see you again!", "mood": "happy", "remember": ""}
	elif last.contains("love") or last.contains("favorite"):
		reply = {"line": "Oh, I'll keep that in mind!", "mood": "happy", "remember": "Player said: " + last.substr(0, 60)}
	elif last.begins_with("hello") or last.begins_with("hi ") or last == "hi":
		reply = {"line": "Hello, hello! Come to visit me?", "mood": "happy", "remember": ""}
	elif last.contains("remember") or last.contains("gave"):
		var idx := system.find("gave you")
		if idx >= 0:
			reply = {"line": "Of course I remember. You were so kind.", "mood": "happy", "remember": ""}
		else:
			reply = {"line": "Hmm, I don't think you've given me anything yet.", "mood": "neutral", "remember": ""}
	return {"ok": true, "text": JSON.stringify(reply), "error": ""}
