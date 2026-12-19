## The small window the story director has into the game.
## Extend this in your game (see res://scripts/farm_story_world.gd) and give it to the director.
##
## The director never touches game state directly. It only:
##   - reads a flat snapshot of facts to check beat conditions,
##   - reads a short list of true recent events to show the AI,
##   - asks the game to apply a choice's effects (gold, items, friendship...).
class_name StoryWorld
extends RefCounted


## Flat facts the beat conditions can test, e.g.
## { "day": 4, "gold": 320, "rain": true, "friendship": 35, "inv.carrot": 2, "quest": "active" }
## Values should be int, float, bool or String.
func snapshot() -> Dictionary:
	return {}


## Short, true sentences about what the player has done lately, newest first.
## Shown to the AI so it can pick a beat that fits the player's story.
func recent_history() -> PackedStringArray:
	return PackedStringArray()


## Apply a choice's game effects. Keys the director passes through untouched,
## e.g. { "gold": 50, "energy": -10, "friendship": 5, "items": {"carrot": -1}, "fact": "..." }.
## Story flags ("set_flags", "clear_flags") are handled by the director itself.
func apply_effects(_effects: Dictionary) -> void:
	pass


## What villagers and the narrator call the player.
func player_name() -> String:
	return "the farmer"
