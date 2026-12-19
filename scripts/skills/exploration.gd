## The Exploration skill tree: its perks (data) and the rules those perks change.
## Exploration levels up by doing it (Oblivion style): walking, finding new places,
## chopping trees, fishing and foraging all give Exploration XP (_sk().add_xp).
##
## The framework (XP, levels, points, learning, saving, the skills screen) is skills.gd.
## This file only:
##   - lists the perks (PERKS) for the framework to draw and learn;
##   - gives XP for each action (the on_* hooks, one line each in main.gd / wood.gd);
##   - turns perk bonuses into numbers for walking, chopping, fishing and foraging.
## Effects are read on use with _sk().bonus(stat); with no perks every helper returns the base value.
class_name ExplorationSkill
extends RefCounted

const TREE := "exploration"
const HINT := "Rises when you walk, find new places, chop trees and fish."

## XP for each action. Walking gives 1 XP per WALK_TILES tiles walked.
## A busy day of walking, chopping and fishing is about 100 XP (see SKILLS.md).
const XP := {
	"walk": 1,       # per WALK_TILES tiles walked
	"area": 1,       # walking into another area
	"new_area": 20,  # the first time you ever walk into it
	"swing": 1,      # each axe swing that lands
	"felled": 4,     # extra when the tree comes down
	"cast": 1,       # each cast
	"catch": 4,      # landing a fish, times its difficulty (1..3)
	"forage": 3,     # finding something while walking
}
const WALK_TILES := 12

## Columns: 0 = trails and foraging, 1 = woodcraft, 2 = angling. Rows go down with skill level.
const PERKS := {
	# Row 0: the three paths
	"explore_trail_legs": {
		"name": "Trail Legs", "desc": "Walk 10% faster per rank.",
		"row": 0, "col": 0, "ranks": 2, "cost": 1, "min_level": 1,
		"effects": {"explore_walk_speed": 0.10},
	},
	"explore_steady_axe": {
		"name": "Steady Axe", "desc": "Axe swings cost 2 energy instead of 3.",
		"row": 0, "col": 1, "cost": 1, "min_level": 1,
		"effects": {"explore_chop_energy": -1},
	},
	"explore_light_cast": {
		"name": "Light Cast", "desc": "Casting a line costs 1 energy instead of 3.",
		"row": 0, "col": 2, "cost": 1, "min_level": 1,
		"effects": {"explore_cast_energy": -2},
	},
	# Row 1
	"explore_forager": {
		"name": "Forager", "desc": "While walking you sometimes spot seeds, coins or kindling (12% every 12 tiles).",
		"row": 1, "col": 0, "cost": 1, "min_level": 3, "requires": ["explore_trail_legs"],
		"effects": {"explore_forage_chance": 0.12},
	},
	"explore_lumberjack": {
		"name": "Lumberjack", "desc": "Fell a tree in 2 swings instead of 3.",
		"row": 1, "col": 1, "cost": 2, "min_level": 3, "requires": ["explore_steady_axe"],
		"effects": {"explore_chop_swings": -1},
	},
	"explore_patient_angler": {
		"name": "Patient Angler", "desc": "Fishing is easier: 30% wider calm zone, slower light, more time to hook.",
		"row": 1, "col": 2, "cost": 2, "min_level": 3, "requires": ["explore_light_cast"],
		"effects": {"explore_fishing_ease": 1},
	},
	# Row 2
	"explore_keen_eye": {
		"name": "Keen Eye", "desc": "Find things twice as often, and felled trees may drop seeds (30%).",
		"row": 2, "col": 0, "cost": 2, "min_level": 6, "requires": ["explore_forager"],
		"effects": {"explore_forage_chance": 0.12, "explore_tree_seeds": 0.30},
	},
	"explore_forester": {
		"name": "Forester", "desc": "+2 wood from every tree, and stumps grow back in 3 days instead of 5.",
		"row": 2, "col": 1, "cost": 2, "min_level": 6, "requires": ["explore_lumberjack"],
		"effects": {"explore_wood_yield": 2, "explore_regrow_days": -2},
	},
	"explore_fishers_luck": {
		"name": "Old Fisher's Luck", "desc": "Rare fish bite 3 times as often, and cutting through ice is free.",
		"row": 2, "col": 2, "cost": 2, "min_level": 6, "requires": ["explore_patient_angler"],
		"effects": {"explore_rare_fish": 2, "explore_ice_free": 1},
	},
	# Row 3: one capstone per path
	"explore_wayfarer": {
		"name": "Wayfarer", "desc": "Walk 15% faster again, and wake with 20 extra energy (over the max).",
		"row": 3, "col": 0, "cost": 3, "min_level": 10, "requires": ["explore_keen_eye"],
		"effects": {"explore_walk_speed": 0.15, "explore_morning_energy": 20},
	},
	"explore_second_wind": {
		"name": "Woodland Lungs", "desc": "+20 max energy.",
		"row": 3, "col": 1, "cost": 3, "min_level": 10, "requires": ["explore_forester"],
		"effects": {"max_energy": 20},
	},
	"explore_anglers_pride": {
		"name": "Angler's Pride", "desc": "Fish sell for 25% more.",
		"row": 3, "col": 2, "cost": 3, "min_level": 10, "requires": ["explore_fishers_luck"],
		"effects": {"explore_fish_price": 0.25},
	},
}


## skills.gd, loaded at run time: it names the Game autoload, so naming the Skills class here would
## stop fishing.gd / wood.gd (which call this file) compiling inside `-s` test scripts.
static func _sk() -> GDScript:
	return load("res://scripts/skills.gd")


static func _b(stat: String) -> float:
	return _sk().bonus(stat)


static func _game() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("/root/Game") if tree else null


static func gain(amount: int, why: String = "") -> void:
	if amount > 0:
		_sk().add_xp(TREE, amount, why)


# ---------- what the perks change (base value in, value with perks out) ----------

static func walk_speed(base: float) -> float:
	return base * (1.0 + _b("explore_walk_speed"))


static func chop_energy(base: int) -> int:
	return maxi(1, base + int(_b("explore_chop_energy")))


static func chop_swings(base: int) -> int:
	return maxi(1, base + int(_b("explore_chop_swings")))


static func wood_yield(base: int) -> int:
	return base + int(_b("explore_wood_yield"))


static func regrow_days(base: int) -> int:
	return maxi(1, base + int(_b("explore_regrow_days")))


static func cast_energy(base: int) -> int:
	return maxi(1, base + int(_b("explore_cast_energy")))


static func ice_energy(base: int) -> int:
	return 0 if _b("explore_ice_free") > 0.0 else base


## Fishing minigame tuning for one level ({"zone", "speed", "reels", "hook"}), with Patient Angler.
static func minigame_level(L: Dictionary) -> Dictionary:
	if _b("explore_fishing_ease") <= 0.0:
		return L
	var out := L.duplicate()
	out["zone"] = minf(0.45, float(L["zone"]) * 1.3)
	out["speed"] = float(L["speed"]) * 0.85
	out["hook"] = float(L["hook"]) + 0.4
	return out


## Bite weight for a fish of this difficulty (3 = rare).
static func fish_weight(weight: int, level: int) -> int:
	if level >= 3:
		return weight * (1 + int(_b("explore_rare_fish")))
	return weight


static func fish_price(base: int) -> int:
	return int(round(base * (1.0 + _b("explore_fish_price"))))


## Energy over the max you wake up with (Wayfarer).
static func morning_energy() -> int:
	return int(_b("explore_morning_energy"))


# ---------- foraging ----------

static func forage_chance() -> float:
	return _b("explore_forage_chance")


## Roll a find (or force one). Gives it to the player and returns
## {"kind": "seeds"/"gold"/"wood", "id", "qty", "msg"}, or {} for nothing.
static func forage(rng: RandomNumberGenerator = null, force := false) -> Dictionary:
	var game := _game()
	if game == null:
		return {}
	var r := _rng(rng)
	if not force and r.randf() >= forage_chance():
		return {}
	var roll := r.randf()
	var out := {}
	if roll < 0.45:
		var crop := _seed_in_season(game, r)
		if crop != "":
			out = {"kind": "seeds", "id": crop + "_seed", "qty": 1,
				"msg": "You spot a dropped packet of %s seeds in the grass!" % String(game.CROPS[crop]["name"]).to_lower()}
	if out.is_empty() and roll < 0.75:
		var g := r.randi_range(5, 15)
		out = {"kind": "gold", "id": "gold", "qty": g, "msg": "Something glints by the path: %dg!" % g}
	if out.is_empty():
		out = {"kind": "wood", "id": "wood", "qty": 1, "msg": "You pick up a nice piece of fallen wood."}
	_give(game, out)
	gain(XP["forage"], "foraging")
	return out


## Keen Eye: a felled tree may drop an in-season seed packet. Returns the message, or "".
static func tree_drop(rng: RandomNumberGenerator = null, force := false) -> String:
	var chance := _b("explore_tree_seeds")
	var game := _game()
	if game == null or chance <= 0.0:
		return ""
	var r := _rng(rng)
	if not force and r.randf() >= chance:
		return ""
	var crop := _seed_in_season(game, r)
	if crop == "":
		return ""
	_give(game, {"kind": "seeds", "id": crop + "_seed", "qty": 1})
	return "A packet of %s seeds tumbles out of the branches!" % String(game.CROPS[crop]["name"]).to_lower()


static func _rng(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng:
		return rng
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r


static func _seed_in_season(game: Node, r: RandomNumberGenerator) -> String:
	var opts := []
	for c in game.CROPS:
		if game.in_season(c):
			opts.append(c)
	if opts.is_empty():
		return ""
	return opts[r.randi_range(0, opts.size() - 1)]


static func _give(game: Node, f: Dictionary) -> void:
	if f["kind"] == "gold":
		game.gold += int(f["qty"])
	else:
		game.inv[f["id"]] = int(game.inv.get(f["id"], 0)) + int(f["qty"])
		if f["kind"] == "seeds":
			game.rebuild_slots()
	game.changed.emit()


# ---------- usage hooks (one line each in the hot spots) ----------

const BASE_STEP := 0.15  # the player's step_time with no perks (walker.gd)
static var _last_px := Vector2.INF
static var _last_area := ""


## main._process, every frame before the player moves: sets the player's walking speed from
## the perks (free walking and tap-to-walk both), and counts the ground walked since last frame.
## Every WALK_TILES tiles: 1 XP and, with Forager, a chance to find something (shown as a toast).
static func on_frame(player: Walker, area: String) -> void:
	var mult := 1.0 + _b("explore_walk_speed")
	player.step_time = BASE_STEP / mult
	player.speed = 16.0 / player.step_time
	var moved := 0.0
	if area == _last_area and _last_px != Vector2.INF:
		moved = player.px.distance_to(_last_px)
		if moved > 16.0:  # placed somewhere (area change, morning, load): not walking
			moved = 0.0
	_last_px = player.px
	_last_area = area
	var msg := on_walked(moved)
	if msg != "":
		_game().toast.emit(msg)


## Count px art pixels of walking. Returns a forage find's message, or "".
static func on_walked(px: float) -> String:
	if px <= 0.0 or not _sk().ready():
		return ""
	var d: Dictionary = _sk().data(TREE)
	d["walk_px"] = float(d.get("walk_px", 0.0)) + px
	var chunk := 16.0 * WALK_TILES
	var msg := ""
	while float(d["walk_px"]) >= chunk:
		d["walk_px"] = float(d["walk_px"]) - chunk
		gain(XP["walk"], "walking")
		if msg == "":
			msg = String(forage().get("msg", ""))
	return msg


## main.go_to_area when the area changes. Returns true the first time you ever go there.
static func on_area_entered(area: String) -> bool:
	if not _sk().ready():
		return false
	var d: Dictionary = _sk().data(TREE)
	var seen: Array = d.get("seen_areas", [])
	if not seen.has("farm"):
		seen.append("farm")  # you start on the farm, it isn't a discovery
	if not seen.has(area):
		seen.append(area)
		d["seen_areas"] = seen
		gain(XP["new_area"], "new place")
		return true
	d["seen_areas"] = seen
	gain(XP["area"], "travel")
	return false


## Wood.chop after a swing lands.
static func on_swing(felled: bool) -> void:
	gain(XP["swing"] + (XP["felled"] if felled else 0), "chopping")


static func on_cast() -> void:
	gain(XP["cast"], "fishing")


static func on_catch(level: int) -> void:
	gain(XP["catch"] * clampi(level, 1, 3), "fishing")
