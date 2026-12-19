## Who a villager is. Written by you (the designer), never by the model.
## Make one .tres per villager (see res://villagers/mira.tres).
class_name VillagerProfile
extends Resource

@export var id: StringName = &"villager"
@export var display_name: String = "Villager"
## A few sentences: job, personality, what they care about.
@export_multiline var persona: String = ""
## How they talk: word choice, quirks, sentence length.
@export_multiline var speech_style: String = ""
@export var likes: PackedStringArray = []
@export var dislikes: PackedStringArray = []
## Things they know but only share when friendship is high (>= secret_friendship).
@export_multiline var secret: String = ""
@export var secret_friendship: int = 60
## Used when the model is offline or fails, so the game never stalls.
@export var fallback_lines: PackedStringArray = ["Oh! Hello there.", "Nice weather today, isn't it?"]


func likes_item(item: String) -> bool:
	return _matches(item, likes)


func dislikes_item(item: String) -> bool:
	return _matches(item, dislikes)


func random_fallback_line() -> String:
	if fallback_lines.is_empty():
		return "..."
	return fallback_lines[randi() % fallback_lines.size()]


static func _matches(item: String, words: PackedStringArray) -> bool:
	var a := item.to_lower().strip_edges()
	for w in words:
		var b := w.to_lower().strip_edges()
		if b.is_empty():
			continue
		if a == b or a.contains(b) or b.contains(a):
			return true
	return false
