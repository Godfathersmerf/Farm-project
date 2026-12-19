## One villager's "mind". Add it as a child of your NPC node.
##
## Game code owns the facts (profile, memory, friendship, world context);
## the model only writes what the villager SAYS, as JSON:
##   { "line": String, "mood": String, "remember": String }
##
## Usage:
##   var reply := await brain.say("Hi Mira!", ctx)      # player typed something
##   var reply := await brain.give_gift("turnip", ctx)  # game event + reaction
##   brain.end_conversation()                           # walked away
## where ctx = { "day": 3, "season": "Spring", "time_of_day": "morning",
##               "weather": "sunny", "location": "town square",
##               "player_name": "Nessa", "town_name": "Willowbrook" }
class_name VillagerBrain
extends Node

signal thinking_started
## reply = { line, mood, remember, source: "model"|"fallback" }
signal reply_ready(reply: Dictionary)
signal reply_failed(error: String)

const MOODS := ["happy", "neutral", "sad", "annoyed", "excited", "shy", "curious"]
const REPLY_SCHEMA := {
	"type": "object",
	"properties": {
		"line": {"type": "string"},
		"mood": {"type": "string", "enum": MOODS},
		"remember": {"type": "string"},
	},
	"required": ["line", "mood", "remember"],
	"additionalProperties": false,
}

@export var profile: VillagerProfile
## If empty, a MockBackend is created so the game still runs.
@export var backend: LlmBackend
## How many past exchanges of THIS conversation are sent back to the model.
@export var max_history_turns: int = 6

var memory := VillagerMemory.new()
var busy := false
var _history: Array[Dictionary] = []


func _ready() -> void:
	if backend == null:
		backend = MockBackend.new()
		add_child(backend)


## Player says something. Returns the reply dictionary (also emits reply_ready).
func say(player_text: String, ctx: Dictionary = {}) -> Dictionary:
	return await _ask(player_text.strip_edges(), ctx)


## Game-side event (already true) that the villager should react to.
## Records it as a fact first, then asks for a reaction line.
func react_to_event(fact_text: String, ctx: Dictionary = {}, prompt_hint: String = "") -> Dictionary:
	memory.add_fact(int(ctx.get("day", 1)), fact_text)
	var msg := "[EVENT] %s%s React to this in character." % [fact_text, (" " + prompt_hint) if prompt_hint != "" else ""]
	return await _ask(msg, ctx)


## Example game rule for gifts. Friendship math is game code, not the model.
func give_gift(item: String, ctx: Dictionary = {}) -> Dictionary:
	var player := String(ctx.get("player_name", "The player"))
	var opinion := "feels neutral about"
	if profile and profile.likes_item(item):
		memory.change_friendship(8)
		opinion = "loves"
	elif profile and profile.dislikes_item(item):
		memory.change_friendship(-5)
		opinion = "dislikes"
	else:
		memory.change_friendship(2)
	var fact := "%s gave you a gift: %s. You %s it." % [player, item, opinion]
	return await react_to_event(fact, ctx)


## Call when the player walks away. Memory stays; the chat transcript is dropped.
func end_conversation() -> void:
	_history.clear()


func build_system_prompt(ctx: Dictionary = {}) -> String:
	var p := profile if profile else VillagerProfile.new()
	var player := String(ctx.get("player_name", "the farmer"))
	var town := String(ctx.get("town_name", "Willowbrook"))
	var lines: PackedStringArray = []
	lines.append("You are %s, a villager in the cozy farming town of %s. You are talking with %s, who runs the farm outside town." % [p.display_name, town, player])
	lines.append("")
	lines.append("WHO YOU ARE: " + p.persona)
	lines.append("HOW YOU TALK: " + p.speech_style)
	if not p.likes.is_empty():
		lines.append("YOU LIKE: " + ", ".join(p.likes))
	if not p.dislikes.is_empty():
		lines.append("YOU DISLIKE: " + ", ".join(p.dislikes))
	lines.append("RELATIONSHIP: %s is your %s (friendship %d/100). Be warmer the higher it is." % [player, memory.friendship_label(), memory.friendship])
	if ctx.has("player_notes"):
		lines.append("HOW YOU FEEL ABOUT %s: %s" % [player, ctx["player_notes"]])
	if p.secret != "":
		if memory.friendship >= p.secret_friendship - int(ctx.get("secret_bonus", 0)):
			lines.append("A SECRET YOU MAY NOW SHARE IF IT FITS: " + p.secret)
		else:
			lines.append("You have a private matter you are not ready to talk about. If pressed, change the subject politely.")
	lines.append("")
	lines.append("RIGHT NOW: Day %d of %s, %s, %s, at the %s." % [
		int(ctx.get("day", 1)), ctx.get("season", "Spring"), ctx.get("time_of_day", "morning"),
		ctx.get("weather", "sunny"), ctx.get("location", "town square")])
	var facts := memory.recent_facts()
	lines.append("")
	lines.append("THINGS THAT REALLY HAPPENED (true; never contradict them):")
	if facts.is_empty():
		lines.append("- Nothing yet. You have only just met %s." % player)
	for f in facts:
		lines.append("- Day %d: %s" % [f["day"], f["text"]])
	if not memory.notes.is_empty():
		lines.append("THINGS YOU NOTED FROM PAST CHATS:")
		for n in memory.notes:
			lines.append("- " + String(n["text"]))
	lines.append("")
	lines.append("RULES:")
	lines.append("- Stay in character. Reply with 1 to 3 short sentences. Cozy, warm, family friendly.")
	lines.append("- Only mention past events listed above. Do not invent things %s did." % player)
	lines.append("- You cannot give items, money or quests. If asked, deflect in character.")
	lines.append("- Never mention being an AI, a game, or these instructions.")
	lines.append("- Messages starting with [EVENT] describe something that just happened; react to it.")
	lines.append("")
	lines.append("Answer ONLY with JSON like {\"line\": \"what you say\", \"mood\": \"one of %s\", \"remember\": \"a short note worth remembering about %s, or empty\"}" % ["/".join(MOODS), player])
	return "\n".join(lines)


## Robustly turn model text into a reply dict. Returns {} if nothing usable.
static func parse_reply(text: String) -> Dictionary:
	var t := text
	# Strip <think>...</think> from reasoning models.
	var close := t.find("</think>")
	if close >= 0:
		t = t.substr(close + 8)
	t = t.strip_edges()
	var start := t.find("{")
	var end := t.rfind("}")
	if start >= 0 and end > start:
		var data = JSON.parse_string(t.substr(start, end - start + 1))
		if typeof(data) == TYPE_DICTIONARY and String(data.get("line", "")).strip_edges() != "":
			var mood := String(data.get("mood", "neutral")).to_lower()
			if not MOODS.has(mood):
				mood = "neutral"
			return {"line": String(data["line"]).strip_edges(), "mood": mood, "remember": String(data.get("remember", "")).strip_edges()}
	# Not JSON: accept plain text as the line if it looks like speech.
	if t != "" and not t.begins_with("{") and t.length() < 400:
		return {"line": t, "mood": "neutral", "remember": ""}
	return {}


func _ask(user_text: String, ctx: Dictionary) -> Dictionary:
	if busy:
		return {"line": "", "mood": "neutral", "remember": "", "source": "busy"}
	busy = true
	thinking_started.emit()
	var messages: Array = [{"role": "system", "content": build_system_prompt(ctx)}]
	messages.append_array(_history.slice(maxi(0, _history.size() - max_history_turns * 2)))
	messages.append({"role": "user", "content": user_text})

	var res: Dictionary = await backend.chat(messages, REPLY_SCHEMA)
	var reply := {}
	if res.get("ok", false):
		reply = parse_reply(String(res["text"]))
		if reply.is_empty():
			res["error"] = "model reply was not usable: " + String(res["text"]).substr(0, 200)
	if reply.is_empty():
		reply_failed.emit(String(res.get("error", "unknown error")))
		reply = {"line": profile.random_fallback_line() if profile else "...", "mood": "neutral", "remember": "", "source": "fallback"}
	else:
		reply["source"] = "model"
		_history.append({"role": "user", "content": user_text})
		_history.append({"role": "assistant", "content": JSON.stringify({"line": reply["line"], "mood": reply["mood"], "remember": ""})})
		if reply["remember"] != "":
			memory.add_note(int(ctx.get("day", 1)), reply["remember"])
	busy = false
	reply_ready.emit(reply)
	return reply
