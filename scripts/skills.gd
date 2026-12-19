## Levels, skill points and skill trees: the shared framework. Spec: demo/docs/SKILLS.md.
##
## Two kinds of growth, both saved in _g().skills:
## 1. Player level (Kingdom Hearts style). Every XP you earn in any skill also counts toward your
##    level; each new level gives 1 SP that can be spent in ANY tree.
## 2. Skills that level by use (Oblivion style): farming, combat, speech, exploration. Each skill
##    level gives 1 point for THAT tree only. A perk can also need a minimum skill level.
##
## Each tree is its own file (TREE_FILES) with `const PERKS := {...}` and its own hooks; the tree
## threads own those files. Game code reads perk effects through bonus(stat) / rank(perk).
##
## _g().skills = {"xp": total XP, "level": 1.., "sp": unspent SP,
##   "skills": {id: {"xp": XP toward next skill level, "level": 1..}},
##   "points": {id: unspent tree points}, "perks": {perk id: rank},
##   "applied": {"max_energy": n, "max_water": n}  (bonuses already added to Game's numbers),
##   "data": {}  (free space for tree files, e.g. data["exploration"] = {...}; saved as JSON),
##   "news": [level-up messages waiting to be shown]}
class_name Skills
extends RefCounted

const SKILLS := ["farming", "combat", "speech", "exploration"]
const NAMES := {"farming": "Farming", "combat": "Combat", "speech": "Speech", "exploration": "Exploration"}
const TREE_FILES := {
	"farming": "res://scripts/skills/farming.gd",
	"combat": "res://scripts/skills/combat.gd",
	"speech": "res://scripts/skills/speech.gd",
	"exploration": "res://scripts/skills/exploration.gd",
}
const MAX_SKILL := 20
## Stats the framework itself applies to Game (others are read on use by the tree's own code).
const BASE_ENERGY := 100

static var _perks := {}  # perk id -> entry (with "id" and "skill" filled in), loaded from TREE_FILES


# ---------- perk registry ----------

## Every perk of every tree: id -> {id, skill, name, desc, ranks, cost, requires, requires_any,
## min_level, row, col, effects}. Defaults filled in.
static func perks() -> Dictionary:
	if _perks.is_empty():
		for skill in SKILLS:
			var script = load(TREE_FILES[skill])
			if script == null:
				continue
			var list: Dictionary = script.PERKS
			for id in list:
				var p: Dictionary = {"ranks": 1, "cost": 1, "requires": [], "requires_any": false, "min_level": 1,
					"row": 0, "col": 1, "effects": {}, "desc": "", "name": String(id).capitalize()}
				p.merge(list[id], true)
				p["id"] = String(id)
				p["skill"] = skill
				_perks[String(id)] = p
	return _perks


static func perk(id: String) -> Dictionary:
	return perks().get(id, {})


## Perks of one tree, in file order.
static func tree(skill: String) -> Array:
	return perks().values().filter(func(p): return p["skill"] == skill)


# ---------- state ----------

static func new_state() -> Dictionary:
	var s := {"xp": 0, "level": 1, "sp": 0, "skills": {}, "points": {}, "perks": {},
		"applied": {"max_energy": 0, "max_water": 0}, "data": {}, "news": []}
	for k in SKILLS:
		s["skills"][k] = {"xp": 0, "level": 1}
		s["points"][k] = 0
	return s


## Rebuild from a save. Missing or older saves start fresh; unknown perk ids are dropped.
static func state_from(d) -> Dictionary:
	var s := new_state()
	if typeof(d) != TYPE_DICTIONARY:
		return s
	s["xp"] = int(d.get("xp", 0))
	s["level"] = maxi(1, int(d.get("level", 1)))
	s["sp"] = int(d.get("sp", 0))
	for k in SKILLS:
		var sk: Dictionary = d.get("skills", {}).get(k, {})
		s["skills"][k] = {"xp": int(sk.get("xp", 0)), "level": clampi(int(sk.get("level", 1)), 1, MAX_SKILL)}
		s["points"][k] = int(d.get("points", {}).get(k, 0))
	var pk: Dictionary = d.get("perks", {})
	for id in pk:
		if perks().has(String(id)):
			s["perks"][String(id)] = clampi(int(pk[id]), 0, int(perk(id)["ranks"]))
	for k in ["max_energy", "max_water"]:
		s["applied"][k] = int(d.get("applied", {}).get(k, 0))
	var data = d.get("data", {})
	s["data"] = data.duplicate(true) if typeof(data) == TYPE_DICTIONARY else {}
	return s


## The Game autoload, looked up at run time so -s test scripts that use Skills still compile.
static func _g() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Game") if tree else null


static func st() -> Dictionary:
	return _g().skills


static func ready() -> bool:
	return _g() != null and not _g().skills.is_empty()


# ---------- XP and levels ----------

## XP to go from player level L to L+1.
static func level_need(level: int) -> int:
	return 60 + 40 * level


## XP to go from skill level L to L+1.
static func skill_need(level: int) -> int:
	return 20 * level


## [XP into this player level, XP the level needs].
static func level_progress() -> Array:
	var used := 0
	for l in range(1, int(st()["level"])):
		used += level_need(l)
	return [int(st()["xp"]) - used, level_need(int(st()["level"]))]


## THE call for earning XP: use of a skill. Adds skill XP and the same player XP, levelling
## both as needed (skill level -> +1 tree point, player level -> +1 SP). reason is for debugging.
## Returns {"level": player levels gained, "skill": skill levels gained}.
static func add_xp(skill: String, amount: int, reason := "") -> Dictionary:
	var out := {"level": 0, "skill": 0}
	if amount <= 0 or not SKILLS.has(skill) or not ready():
		return out
	var s := st()
	var sk: Dictionary = s["skills"][skill]
	if int(sk["level"]) < MAX_SKILL:
		sk["xp"] = int(sk["xp"]) + amount
		while int(sk["level"]) < MAX_SKILL and int(sk["xp"]) >= skill_need(int(sk["level"])):
			sk["xp"] = int(sk["xp"]) - skill_need(int(sk["level"]))
			sk["level"] = int(sk["level"]) + 1
			s["points"][skill] = int(s["points"][skill]) + 1
			out["skill"] += 1
			_news("%s %d!  +1 %s point" % [NAMES[skill], sk["level"], NAMES[skill].to_lower()])
		if int(sk["level"]) >= MAX_SKILL:
			sk["xp"] = 0
	s["xp"] = int(s["xp"]) + amount
	while level_progress()[0] >= level_progress()[1]:
		s["level"] = int(s["level"]) + 1
		s["sp"] = int(s["sp"]) + 1
		out["level"] += 1
		_news("Level %d!  +1 SP for any skill tree" % s["level"])
	if OS.is_debug_build() and reason != "" and OS.has_environment("SKILLS_DEBUG"):
		print("xp %s +%d (%s)" % [skill, amount, reason])
	_g().changed.emit()
	return out


static func _news(t: String) -> void:
	st()["news"].append(t)


## Next level-up message (the HUD shows these as banners), or "".
static func pop_news() -> String:
	var n: Array = st()["news"]
	return String(n.pop_front()) if not n.is_empty() else ""


static func skill_level(skill: String) -> int:
	return int(st()["skills"][skill]["level"]) if ready() else 1


## Points you can spend in this tree: its own points plus SP.
static func points_for(skill: String) -> int:
	return int(st()["points"][skill]) + int(st()["sp"])


static func unspent() -> int:
	var n := int(st()["sp"])
	for k in SKILLS:
		n += int(st()["points"][k])
	return n


# ---------- perks ----------

## Ranks taken in a perk (0 = not taken).
static func rank(id: String) -> int:
	return int(st()["perks"].get(id, 0)) if ready() else 0


static func has(id: String) -> bool:
	return rank(id) > 0


## Sum of effects[stat] x rank over every perk taken, in any tree. 0.0 if none.
## e.g. bonus("max_energy") -> 15.0, bonus("sell_crops") -> 0.15.
static func bonus(stat: String) -> float:
	if not ready():
		return 0.0
	var total := 0.0
	for id in st()["perks"]:
		var p := perk(id)
		if p.is_empty():
			continue
		total += float(p["effects"].get(stat, 0.0)) * int(st()["perks"][id])
	return total


## "" if you can take the next rank now, otherwise why not (shown on the Learn button).
static func why_not(id: String) -> String:
	var p := perk(id)
	if p.is_empty():
		return "Unknown perk"
	if rank(id) >= int(p["ranks"]):
		return "Learned" if int(p["ranks"]) == 1 else "Maxed"
	var reqs: Array = p["requires"]
	if not reqs.is_empty():
		var have := reqs.filter(func(r): return has(r)).size()
		if (p["requires_any"] and have == 0) or (not p["requires_any"] and have < reqs.size()):
			var names: PackedStringArray = []
			for r in reqs:
				names.append(String(perk(r).get("name", r)))
			return "Needs %s" % (" or " if p["requires_any"] else " and ").join(names)
	if skill_level(p["skill"]) < int(p["min_level"]):
		return "Needs %s %d" % [NAMES[p["skill"]], p["min_level"]]
	if points_for(p["skill"]) < int(p["cost"]):
		return "Needs %d point%s" % [p["cost"], "" if int(p["cost"]) == 1 else "s"]
	return ""


## Take the next rank of a perk: tree points first, then SP. Returns true if learned.
## Applies framework stats, then calls the tree file's optional static on_learn(id, rank).
static func learn(id: String) -> bool:
	if why_not(id) != "":
		return false
	var p := perk(id)
	var s := st()
	var cost := int(p["cost"])
	var from_tree := mini(cost, int(s["points"][p["skill"]]))
	s["points"][p["skill"]] = int(s["points"][p["skill"]]) - from_tree
	s["sp"] = int(s["sp"]) - (cost - from_tree)
	s["perks"][id] = rank(id) + 1
	apply_stats()
	var script = load(TREE_FILES[p["skill"]])
	if script != null and script.has_method("on_learn"):
		script.on_learn(id, rank(id))
	_g().changed.emit()
	return true


## Applies the stats the framework owns to Game: bonus("max_energy") and bonus("max_water").
## Only the change since last time is added, so it is safe to call any time (after load, after learning).
static func apply_stats() -> void:
	if not ready():
		return
	var ap: Dictionary = st()["applied"]
	var e := int(bonus("max_energy"))
	var w := int(bonus("max_water"))
	var de := e - int(ap["max_energy"])
	var dw := w - int(ap["max_water"])
	_g().max_energy += de
	_g().energy = clampi(_g().energy + maxi(de, 0), 0, _g().max_energy)
	_g().max_water += dw
	_g().water = clampi(_g().water + maxi(dw, 0), 0, _g().max_water)
	ap["max_energy"] = e
	ap["max_water"] = w


## Free per-tree storage that saves with the game: Skills.data("exploration")["seen"] = {...}.
## Keep it JSON-friendly (strings, numbers, bools, arrays, dictionaries; ints load back as floats).
static func data(skill: String) -> Dictionary:
	var d: Dictionary = st()["data"]
	if not d.has(skill):
		d[skill] = {}
	return d[skill]
