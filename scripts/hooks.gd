## Hooks: the one place feature systems plug into the game, so systems built in parallel don't
## collide in main.gd and game.gd. Each system is one script listed in SYSTEMS. It may define any
## of these static functions (all optional; a missing file or function is skipped):
##   attach(main) -> void                    add nodes or UI once main.gd is ready
##   input(main, event) -> bool              handle an input event; true if used (stops main from using it)
##   use_object(main, obj, slot) -> bool     an areas.gd object whose kind has "system": "<id>" was used
##   overnight() -> void                     after the day ends, before the morning save
##   on_event(name, data) -> void            a game event (Game.notify); see EVENTS below
##   new_state() -> Dictionary               this system's saved state, kept in Game.ext[id] (JSON-friendly)
##   debug_command(cmd, args) -> String      a debug console command; "" if not yours (debug_tools.gd)
##   debug_help() -> Array                   [[usage, what it does], ...] for the console's help
##   talk_choices(who) -> Array              extra choices [{label, fn}] in a villager's talk menu (Hooks.talk_choices)
##   story_facts() -> Dictionary             extra facts for story beat conditions (farm_story_world.gd snapshot)
## Saved state: Hooks.state("cooking") returns Game.ext["cooking"], made from new_state() on first use.
class_name Hooks
extends RefCounted

const SYSTEMS := {
	"quests": "res://scripts/quests.gd",
	"cooking": "res://scripts/cooking.gd",
	"social": "res://scripts/social.gd",
	"bounties": "res://scripts/bounties.gd",
	"smithing": "res://scripts/smithing.gd",
	"delving": "res://scripts/delving.gd",
}

## Core events fired by the game (Game.notify). Systems may fire their own; add them here.
##   area_entered {area}            talked {who}                 gift {who, item}
##   harvested {crop}               fish_caught {fish, level}    tree_felled {area}
##   rock_broken {area, ore}        monster_defeated {kind, area, boss}
##   day_started {day, season}      shipped {item, n}            (one per item kind at day end)
## social.gd: rumor_started {id, tone}  approval_changed {value}  favor_brokered {a, b}
##   election {won, votes: {id: bool}, yes, of}  want_learned {who}
const EVENTS := ["area_entered", "talked", "gift", "harvested", "fish_caught", "tree_felled",
	"rock_broken", "monster_defeated", "day_started", "shipped",
	"bounty_posted", "bounty_done",  # bounties.gd: {id, by, for}; by = "player" or a villager id
	"smelted", "upgraded", "crafted", "order_done",  # smithing.gd
	"unlocked", "chapter_done", "line_done", "fact_learned",  # quests: unlocked {id}, chapter_done {line, n}, line_done {line}, fact_learned {who, kind}
	"rumor_started", "approval_changed", "favor_brokered", "election", "want_learned"]

static var _scripts := {}


static func _g() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Game") if tree else null


## The loaded script for a system, or null if its file doesn't exist yet.
static func script_of(id: String) -> Script:
	if not _scripts.has(id):
		var path: String = SYSTEMS.get(id, "")
		_scripts[id] = load(path) if path != "" and ResourceLoader.exists(path) else null
	return _scripts[id]


static func _has(s: Script, method: String) -> bool:
	if s == null:
		return false
	for m in s.get_script_method_list():
		if m["name"] == method:
			return true
	return false


## Call a static function on every system that has it. Returns the results (nulls skipped).
static func call_all(method: String, args: Array = []) -> Array:
	var out := []
	for id in SYSTEMS:
		var s := script_of(id)
		if _has(s, method):
			var r = s.callv(method, args)
			if r != null:
				out.append(r)
	return out


static func attach(main: Node) -> void:
	call_all("attach", [main])


static func input(main: Node, event: InputEvent) -> bool:
	for id in SYSTEMS:
		var s := script_of(id)
		if _has(s, "input") and s.callv("input", [main, event]):
			return true
	return false


static func use_object(main: Node, obj: Dictionary, slot: Dictionary) -> bool:
	var s := script_of(String(obj.get("system", "")))
	return _has(s, "use_object") and bool(s.callv("use_object", [main, obj, slot]))


## Extra talk-menu choices from every system for this villager (main._talk_menu, townsfolk._menu).
static func talk_choices(who: String) -> Array:
	var out := []
	for r in call_all("talk_choices", [who]):
		out.append_array(r)
	return out


static func overnight() -> void:
	call_all("overnight")


static func on_event(name: String, data: Dictionary) -> void:
	call_all("on_event", [name, data])


## This system's saved state (Game.ext[id]), created from its new_state() the first time.
static func state(id: String) -> Dictionary:
	var g := _g()
	if not g.ext.has(id):
		var s := script_of(id)
		g.ext[id] = s.new_state() if _has(s, "new_state") else {}
	return g.ext[id]


## Quest unlocks (BUILD_PLAN.md contract). Stored in Game.ext["quests"]["unlocks"] so any system can
## check them even before quests.gd exists; quests.gd sets them when a chapter is done.
static func unlocked(id: String) -> bool:
	var g := _g()
	return g != null and g.ext.get("quests", {}).get("unlocks", {}).has(id)


static func unlock(id: String) -> void:
	var q: Dictionary = state("quests")
	if not q.has("unlocks"):
		q["unlocks"] = {}
	q["unlocks"][id] = true
	_g().notify("unlocked", {"id": id})
