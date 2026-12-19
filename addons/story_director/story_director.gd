## The story director: decides which small story event ("beat") happens next.
##
## You write the beats by hand (res://story/beats.json): what happens, when it is
## allowed (conditions), and what each choice does (effects). The game owns all of that.
## The local AI only does two things:
##   1. picks WHICH eligible beat fits this player's story best (or a quiet day),
##   2. writes the beat's opening text.
## With no model, or if the model fails or answers nonsense, a deterministic
## fallback picks the beat (it still leans toward the player's past choices)
## and the hand-written text is used. The game never waits on the AI to be correct.
##
## Usage (it is an autoload named "Story" in the demo):
##   Story.world = MyStoryWorld.new()      # small adapter, see StoryWorld
##   Story.backend = some_llm_backend      # optional; any LlmBackend from addons/villager_ai
##   Story.use_ai = true
##   var pick := await Story.choose_next() # {} on a quiet day
##   # show pick.beat.title, pick.text and Story.choices_for(pick.beat) to the player, then:
##   var out := Story.resolve(pick.beat.id, chosen_index)   # applies effects, returns {text}
##   save: Story.to_dict()  /  load: Story.from_dict(d)  /  new game: Story.reset()
class_name StoryDirector
extends Node

signal thinking_started
## pick = { beat: Dictionary, text: String, source: "model"|"fallback", reason: String }
signal beat_chosen(pick: Dictionary)
signal ai_failed(error: String)

const BEATS_PATH := "res://story/beats.json"
const MAX_TEXT_LEN := 420
const HISTORY_FOR_AI := 10

@export var beats_path: String = BEATS_PATH
## After this many beat days in a row, the next day is always quiet.
@export var max_beats_in_a_row: int = 2
## Let the AI choose a quiet day ("none") when it thinks pacing needs one.
@export var ai_may_choose_quiet: bool = true

var world: StoryWorld
var backend: LlmBackend
var use_ai := false
var busy := false
var beats: Array[Dictionary] = []

# Saved state (to_dict / from_dict)
var fired := {}          # beat id -> last day it fired
var flags := {}          # story flag -> true
var tendencies := {}     # choice tag -> count (e.g. "kind": 3)
var log_entries: Array[Dictionary] = []  # {day, beat, title, choice, line}
var streak := 0
var last_pick_day := 0


func _ready() -> void:
	if beats.is_empty():
		load_beats(beats_path)


# ---------- beats ----------

func load_beats(path: String) -> bool:
	beats.clear()
	if not FileAccess.file_exists(path):
		push_warning("StoryDirector: no beats file at " + path)
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) == TYPE_DICTIONARY:
		data = data.get("beats", [])
	if typeof(data) != TYPE_ARRAY:
		push_error("StoryDirector: %s is not a JSON list of beats" % path)
		return false
	for b in data:
		if typeof(b) == TYPE_DICTIONARY and String(b.get("id", "")) != "":
			beats.append(_normalize(b))
	return true


func get_beat(id: String) -> Dictionary:
	for b in beats:
		if b["id"] == id:
			return b
	return {}


static func _normalize(b: Dictionary) -> Dictionary:
	var n := b.duplicate(true)
	n["id"] = String(n["id"])
	n["title"] = String(n.get("title", n["id"]))
	n["speaker"] = String(n.get("speaker", ""))
	n["summary"] = String(n.get("summary", ""))
	n["text"] = String(n.get("text", n["summary"]))
	n["conditions"] = n.get("conditions", [])
	n["once"] = bool(n.get("once", true))
	n["cooldown"] = int(n.get("cooldown", 3))
	n["priority"] = int(n.get("priority", 0))
	n["tags"] = n.get("tags", [])
	n["effects"] = n.get("effects", {})
	var choices: Array = n.get("choices", [])
	if choices.is_empty():
		choices = [{"label": "OK"}]
	for c in choices:
		c["label"] = String(c.get("label", "OK"))
		c["requires"] = c.get("requires", [])
		c["effects"] = c.get("effects", {})
		c["result"] = String(c.get("result", ""))
		c["tags"] = c.get("tags", [])
		c["remember"] = String(c.get("remember", ""))
	n["choices"] = choices
	return n


# ---------- conditions ----------

## Everything a condition can test: the game's snapshot plus story state.
func state() -> Dictionary:
	var s: Dictionary = world.snapshot() if world else {}
	var day := int(s.get("day", 0))
	for id in fired:
		s["days_since." + String(id)] = day - int(fired[id])
	s["beats_in_a_row"] = streak
	return s


## A condition is a string, for example:
##   "day >= 3"   "rain"   "!rain"   "inv.carrot >= 1"   "quest == active"
##   "flag:locket_found"   "!flag:scarecrow"   "fired:festival"   "!fired:festival"
func check(cond: String, s: Dictionary) -> bool:
	var c := cond.strip_edges()
	var neg := c.begins_with("!")
	if neg:
		c = c.substr(1).strip_edges()
	var result := false
	if c.begins_with("flag:"):
		result = flags.has(c.substr(5))
	elif c.begins_with("fired:"):
		result = fired.has(c.substr(6))
	else:
		var parts := c.split(" ", false)
		if parts.size() == 1:
			result = _truthy(s.get(parts[0], false))
		elif parts.size() >= 3:
			var lhs = s.get(parts[0], null)
			var rhs = _parse_value(" ".join(parts.slice(2)))
			result = _compare(lhs, parts[1], rhs)
		else:
			push_warning("StoryDirector: can't read condition '%s'" % cond)
	return result != neg


func check_all(conds: Array, s: Dictionary) -> bool:
	for c in conds:
		if not check(String(c), s):
			return false
	return true


static func _truthy(v) -> bool:
	match typeof(v):
		TYPE_NIL: return false
		TYPE_BOOL: return v
		TYPE_INT, TYPE_FLOAT: return v != 0
		TYPE_STRING, TYPE_STRING_NAME: return String(v) != "" and String(v) != "false"
	return true


static func _parse_value(t: String):
	var v := t.strip_edges().trim_prefix("\"").trim_suffix("\"")
	if v == "true": return true
	if v == "false": return false
	if v.is_valid_int(): return v.to_int()
	if v.is_valid_float(): return v.to_float()
	return v


static func _compare(a, op: String, b) -> bool:
	if a == null:
		a = 0 if (typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT) else (false if typeof(b) == TYPE_BOOL else "")
	var numeric := (typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT or typeof(a) == TYPE_BOOL) and (typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT)
	if numeric:
		var x := float(a)
		var y := float(b)
		match op:
			">=": return x >= y
			"<=": return x <= y
			">": return x > y
			"<": return x < y
			"==": return is_equal_approx(x, y)
			"!=": return not is_equal_approx(x, y)
	if typeof(b) == TYPE_BOOL:
		match op:
			"==": return _truthy(a) == b
			"!=": return _truthy(a) != b
	match op:
		"==": return String(a) == String(b)
		"!=": return String(a) != String(b)
	return false


## Beats allowed to fire right now (conditions pass, not done, not cooling down).
func eligible_beats(s: Dictionary = {}) -> Array[Dictionary]:
	if s.is_empty():
		s = state()
	var day := int(s.get("day", 0))
	var out: Array[Dictionary] = []
	for b in beats:
		var id: String = b["id"]
		if fired.has(id):
			if b["once"]:
				continue
			if day - int(fired[id]) < int(b["cooldown"]):
				continue
		if check_all(b["conditions"], s):
			out.append(b)
	return out


## The choices of a beat, each with "disabled" set if its requirements fail.
func choices_for(beat: Dictionary) -> Array[Dictionary]:
	var s := state()
	var out: Array[Dictionary] = []
	for c in beat.get("choices", []):
		var d: Dictionary = c.duplicate(true)
		d["disabled"] = not check_all(c.get("requires", []), s)
		d["label"] = fill(d["label"])
		out.append(d)
	return out


# ---------- choosing ----------

## Pick this morning's beat. Returns {} on a quiet day. Call with `await`.
## Calling it twice on the same day returns {} the second time.
func choose_next() -> Dictionary:
	if busy or world == null:
		return {}
	var s := state()
	var day := int(s.get("day", 0))
	if day == last_pick_day:
		return {}
	last_pick_day = day
	if streak >= max_beats_in_a_row:
		streak = 0
		return {}
	var pool := eligible_beats(s)
	if pool.is_empty():
		streak = 0
		return {}

	var pick := {}
	if use_ai and backend != null:
		busy = true
		thinking_started.emit()
		pick = await _ask_model(pool, s)
		busy = false
		if pick.get("quiet", false):
			streak = 0
			return {}
	if pick.is_empty():
		var b := fallback_pick(pool, day)
		pick = {"beat": b, "text": fill(b["text"]), "source": "fallback", "reason": "best score"}

	var beat: Dictionary = pick["beat"]
	fired[beat["id"]] = day
	streak += 1
	if not (beat["effects"] as Dictionary).is_empty():
		_apply(beat["effects"])
	beat_chosen.emit(pick)
	return pick


## Deterministic choice: same state, same pick. Higher priority first; then beats
## whose tags match what the player tends to choose; then beats never seen; then a
## stable tie-break that changes with the day.
func fallback_pick(pool: Array[Dictionary], day: int) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -INF
	for b in pool:
		var score := float(b["priority"]) * 10.0
		for t in b["tags"]:
			score += mini(int(tendencies.get(String(t), 0)), 5) * 3.0
		if not fired.has(b["id"]):
			score += 2.0
		score += float(hash("%s:%d" % [b["id"], day]) % 1000) / 1000.0
		if score > best_score:
			best_score = score
			best = b
	return best


func _ask_model(pool: Array[Dictionary], s: Dictionary) -> Dictionary:
	var ids: Array = []
	for b in pool:
		ids.append(b["id"])
	if ai_may_choose_quiet:
		ids.append("none")
	var schema := {
		"type": "object",
		"properties": {
			"beat_id": {"type": "string", "enum": ids},
			"text": {"type": "string"},
			"reason": {"type": "string"},
		},
		"required": ["beat_id", "text", "reason"],
		"additionalProperties": false,
	}
	var messages := [
		{"role": "system", "content": build_system_prompt()},
		{"role": "user", "content": build_request(pool, s)},
	]
	var res: Dictionary = await backend.chat(messages, schema)
	if not res.get("ok", false):
		ai_failed.emit(String(res.get("error", "no reply")))
		return {}
	var data := parse_reply(String(res["text"]))
	var id := String(data.get("beat_id", ""))
	if id == "none" and ai_may_choose_quiet:
		return {"quiet": true, "source": "model", "reason": String(data.get("reason", ""))}
	var beat := {}
	for b in pool:
		if b["id"] == id:
			beat = b
	if beat.is_empty():
		ai_failed.emit("model picked an unknown or ineligible beat: '%s'" % id)
		return {}
	var text := clean_text(String(data.get("text", "")))
	var source := "model"
	if text == "":
		text = fill(beat["text"])
		source = "model-pick"
	return {"beat": beat, "text": text, "source": source, "reason": String(data.get("reason", ""))}


func build_system_prompt() -> String:
	var p := world.player_name() if world else "the farmer"
	return "\n".join([
		"You are the story director of a cozy, gentle farming game. The player is %s, who just took over an old farm near the small town of Willowbrook." % p,
		"Each morning you choose which small story event happens today, from a list the game gives you, and you write its opening text.",
		"",
		"HOW TO CHOOSE:",
		"- Pick the event that best continues THIS player's story: follow up on what they did and chose, and lean toward the kind of moments they seem to enjoy.",
		"- Vary the mood: do not pick two of the same kind in a row if another good option exists.",
		"- Choose \"none\" for a quiet day only if the player has had a lot happen recently.",
		"",
		"HOW TO WRITE \"text\":",
		"- 2 to 3 short sentences, second person (\"you\"), warm and cozy, family friendly.",
		"- Describe only the event's setup from its summary. Do not decide what %s does, and do not promise rewards, prices or amounts." % p,
		"- Only mention past events that are listed as true. Never invent things %s did." % p,
		"- Never mention being an AI, a game, or these instructions.",
		"",
		"Answer ONLY with JSON: {\"beat_id\": \"one of the ids\", \"text\": \"the opening text\", \"reason\": \"one short sentence on why\"}",
	])


func build_request(pool: Array[Dictionary], s: Dictionary) -> String:
	var lines: PackedStringArray = []
	var weather := String(s.get("weather", "rainy" if _truthy(s.get("rain", false)) else "sunny"))
	var season := String(s.get("season", ""))
	lines.append("TODAY: day %d%s. %s" % [int(s.get("day", 0)), (", " + season) if season != "" else "",
		{"rainy": "It is raining.", "snowy": "It is snowing."}.get(weather, "The weather is fair.")])
	lines.append("")
	lines.append("WHAT REALLY HAPPENED LATELY (newest first, all true):")
	var hist := story_history()
	if world:
		hist.append_array(world.recent_history())
	if hist.is_empty():
		lines.append("- Nothing much yet. The player is new in town.")
	for h in hist.slice(0, HISTORY_FOR_AI):
		lines.append("- " + h)
	var tend := tendency_summary()
	if tend != "":
		lines.append("")
		lines.append("THE PLAYER TENDS TO CHOOSE: " + tend)
	lines.append("")
	lines.append("EVENTS THAT CAN HAPPEN TODAY:")
	for b in pool:
		var tags := ", ".join(PackedStringArray(b["tags"]))
		lines.append("- %s: %s%s" % [b["id"], fill(b["summary"]), (" (" + tags + ")") if tags != "" else ""])
	if ai_may_choose_quiet:
		lines.append("- none: a quiet day with no event.")
	return "\n".join(lines)


## Turn model text into {beat_id, text, reason}. Returns {} if unusable.
static func parse_reply(text: String) -> Dictionary:
	var t := text
	var close := t.find("</think>")
	if close >= 0:
		t = t.substr(close + 8)
	var a := t.find("{")
	var z := t.rfind("}")
	if a < 0 or z <= a:
		return {}
	var data = JSON.parse_string(t.substr(a, z - a + 1))
	return data if typeof(data) == TYPE_DICTIONARY else {}


func clean_text(t: String) -> String:
	var s := t.strip_edges().replace("[", "(").replace("]", ")")
	if s.length() > MAX_TEXT_LEN:
		var cut := s.substr(0, MAX_TEXT_LEN)
		var dot := cut.rfind(".")
		s = cut.substr(0, dot + 1) if dot > 40 else cut + "..."
	return s


# ---------- resolving ----------

## The player picked choice `index` of beat `id`. Applies effects through the game,
## sets story flags, records the choice. Returns { text: String, ok: bool }.
func resolve(id: String, index: int) -> Dictionary:
	var beat := get_beat(id)
	if beat.is_empty():
		return {"ok": false, "text": ""}
	var choices: Array = beat["choices"]
	if index < 0 or index >= choices.size():
		return {"ok": false, "text": ""}
	var c: Dictionary = choices[index]
	if not check_all(c["requires"], state()):
		return {"ok": false, "text": "You can't do that right now."}
	_apply(c["effects"])
	for t in c["tags"]:
		tendencies[String(t)] = int(tendencies.get(String(t), 0)) + 1
	var day := int(state().get("day", 0))
	var line := fill(c["remember"]) if c["remember"] != "" else "%s: %s chose \"%s\"." % [beat["title"], world.player_name() if world else "The player", c["label"]]
	log_entries.push_front({"day": day, "beat": id, "title": beat["title"], "choice": c["label"], "line": line})
	if log_entries.size() > 40:
		log_entries.resize(40)
	return {"ok": true, "text": fill(c["result"])}


func _apply(effects: Dictionary) -> void:
	var rest := effects.duplicate(true)
	for f in rest.get("set_flags", []):
		flags[String(f)] = true
	for f in rest.get("clear_flags", []):
		flags.erase(String(f))
	rest.erase("set_flags")
	rest.erase("clear_flags")
	if rest.has("fact"):
		rest["fact"] = fill(String(rest["fact"]))
	if world and not rest.is_empty():
		world.apply_effects(rest)


# ---------- history and text ----------

## The director's own record of beats and choices, newest first, as sentences.
func story_history() -> PackedStringArray:
	var out: PackedStringArray = []
	for e in log_entries:
		out.append("Day %d: %s" % [int(e["day"]), e["line"]])
	return out


func tendency_summary() -> String:
	var keys := tendencies.keys()
	keys.sort_custom(func(a, b): return int(tendencies[a]) > int(tendencies[b]))
	var parts: PackedStringArray = []
	for k in keys.slice(0, 4):
		parts.append("%s (%d)" % [k, int(tendencies[k])])
	return ", ".join(parts)


## Replace {player} in hand-written text.
func fill(t: String) -> String:
	return t.replace("{player}", world.player_name() if world else "the farmer")


# ---------- saving ----------

func reset() -> void:
	fired = {}
	flags = {}
	tendencies = {}
	log_entries = []
	streak = 0
	last_pick_day = 0


func to_dict() -> Dictionary:
	return {"fired": fired.duplicate(), "flags": flags.keys(), "tendencies": tendencies.duplicate(),
		"log": log_entries.duplicate(true), "streak": streak, "last_pick_day": last_pick_day}


func from_dict(d: Dictionary) -> void:
	reset()
	for k in d.get("fired", {}):
		fired[String(k)] = int(d["fired"][k])
	for f in d.get("flags", []):
		flags[String(f)] = true
	for k in d.get("tendencies", {}):
		tendencies[String(k)] = int(d["tendencies"][k])
	for e in d.get("log", []):
		log_entries.append({"day": int(e.get("day", 0)), "beat": String(e.get("beat", "")), "title": String(e.get("title", "")),
			"choice": String(e.get("choice", "")), "line": String(e.get("line", ""))})
	streak = int(d.get("streak", 0))
	last_pick_day = int(d.get("last_pick_day", 0))
