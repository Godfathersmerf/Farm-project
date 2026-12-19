## What a villager remembers. Lives in the save file (to_dict / from_dict).
##
## facts  = things that really happened, written by GAME CODE (gifts, quests, festivals).
##          The model is told these are true and must not contradict them.
## notes  = short things the MODEL chose to remember from chat ("player loves rain").
##          Capped and trimmed so a chatty session can't bloat the prompt.
## friendship = 0..100, owned by game rules, never set by the model.
class_name VillagerMemory
extends RefCounted

const MAX_FACTS_IN_PROMPT := 8
const MAX_NOTES := 10
const MAX_NOTE_LEN := 120

var friendship: int = 0
var facts: Array[Dictionary] = []   # { "day": int, "text": String }
var notes: Array[Dictionary] = []   # { "day": int, "text": String }


func add_fact(day: int, text: String) -> void:
	facts.append({"day": day, "text": text.strip_edges()})


func add_note(day: int, text: String) -> void:
	var t := text.strip_edges().substr(0, MAX_NOTE_LEN)
	if t.is_empty():
		return
	for n in notes:
		if String(n["text"]).to_lower() == t.to_lower():
			return
	notes.append({"day": day, "text": t})
	while notes.size() > MAX_NOTES:
		notes.pop_front()


func change_friendship(delta: int) -> void:
	friendship = clampi(friendship + delta, 0, 100)


func recent_facts(n: int = MAX_FACTS_IN_PROMPT) -> Array[Dictionary]:
	return facts.slice(maxi(0, facts.size() - n))


func friendship_label() -> String:
	if friendship >= 80: return "close friend"
	if friendship >= 50: return "friend"
	if friendship >= 20: return "friendly acquaintance"
	return "near stranger"


func to_dict() -> Dictionary:
	return {"friendship": friendship, "facts": facts.duplicate(true), "notes": notes.duplicate(true)}


static func from_dict(d: Dictionary) -> VillagerMemory:
	var m := VillagerMemory.new()
	m.friendship = int(d.get("friendship", 0))
	for f in d.get("facts", []):
		m.facts.append({"day": int(f.get("day", 0)), "text": String(f.get("text", ""))})
	for n in d.get("notes", []):
		m.notes.append({"day": int(n.get("day", 0)), "text": String(n.get("text", ""))})
	return m
