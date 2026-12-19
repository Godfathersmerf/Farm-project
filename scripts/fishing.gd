## Fishing rules and data: which fish live where and when, what a cast costs, catching,
## shipping and paying for fish. No drawing here (the minigame is fishing_minigame.gd).
## Game state lives in one dictionary, Game.fishing (see new_state()), so it saves with the game.
class_name Fishing
extends RefCounted

const CAST_ENERGY := 3
## In winter the water is frozen: you chip a hole in the ice first, which costs this much more.
const ICE_EXTRA := 3

## Where you can fish, by area. A new area with water gets an entry here (the forest, the beach...).
const SPOTS := {"farm": "pond", "town": "river"}
const SPOT_NAMES := {"pond": "the farm pond", "river": "the river"}

## Every fish. spot: where it lives. hours: [from, to) in game hours (to may pass midnight, 6 to 26).
## seasons: [] means any season. rain: true = only bites in the rain. weight: how often it bites
## compared with the others that can bite right now. level: 1 easy to 3 hard (the minigame).
## Prices are in gold, about what a crop of the same effort sells for.
const FISH := {
	"sunfish": {"name": "Sunfish", "spot": "pond", "hours": [6, 19], "seasons": ["spring", "summer"], "weight": 10, "level": 1, "sell": 30},
	"carp": {"name": "Pond Carp", "spot": "pond", "hours": [6, 26], "seasons": [], "weight": 8, "level": 1, "sell": 40},
	"catfish": {"name": "Mud Catfish", "spot": "pond", "hours": [18, 26], "seasons": [], "weight": 5, "level": 2, "sell": 90},
	"koi": {"name": "Golden Koi", "spot": "pond", "hours": [6, 10], "seasons": ["spring", "fall"], "weight": 1, "level": 3, "sell": 220},
	"chub": {"name": "River Chub", "spot": "river", "hours": [6, 26], "seasons": [], "weight": 10, "level": 1, "sell": 30},
	"trout": {"name": "Speckled Trout", "spot": "river", "hours": [6, 12], "seasons": ["spring", "fall"], "weight": 6, "level": 2, "sell": 65},
	"perch": {"name": "Sunset Perch", "spot": "river", "hours": [12, 20], "seasons": ["summer", "fall"], "weight": 6, "level": 2, "sell": 70},
	"eel": {"name": "Moss Eel", "spot": "river", "hours": [20, 26], "seasons": [], "weight": 4, "level": 2, "sell": 110, "rain_bonus": 3},
	"icefish": {"name": "Frost Smelt", "spot": "pond", "hours": [8, 18], "seasons": ["winter"], "weight": 8, "level": 2, "sell": 75},
	"pike": {"name": "Old Willow Pike", "spot": "river", "hours": [16, 22], "seasons": [], "weight": 1, "level": 3, "sell": 260, "rain_only": true},
}


static func new_state() -> Dictionary:
	return {"bag": {}, "bin": {}, "caught": {}}


## Older saves without fishing start with an empty bag.
static func state_from(d) -> Dictionary:
	var s := new_state()
	if typeof(d) != TYPE_DICTIONARY:
		return s
	for part in s:
		var src = d.get(part, {})
		if typeof(src) == TYPE_DICTIONARY:
			for k in src:
				if FISH.has(k):
					s[part][k] = int(src[k])
	return s


static func spot_for(area: String) -> String:
	return SPOTS.get(area, "")


## The season the game is in (Game.season()), or spring if there is no Game.
static func current_season() -> String:
	var game = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/Game")
	if game == null:
		return "spring"
	# Game.season() is a function since the seasons feature; older builds had no seasons.
	var s = game.season() if game.has_method("season") else game.get("season")
	if typeof(s) == TYPE_STRING and s != "":
		return s.to_lower()
	return "spring"


static func _in_hours(f: Dictionary, minute: int) -> bool:
	var h := minute / 60.0
	return h >= f["hours"][0] and h < f["hours"][1]


## Fish that can bite at this spot right now, with how likely each is: [[id, weight], ...].
static func biting(spot: String, minute: int, season: String, rain: bool) -> Array:
	var out := []
	for id in FISH:
		var f: Dictionary = FISH[id]
		if f["spot"] != spot or not _in_hours(f, minute):
			continue
		if not f["seasons"].is_empty() and not f["seasons"].has(season):
			continue
		if f.get("rain_only", false) and not rain:
			continue
		var w: int = f["weight"] + (int(f.get("rain_bonus", 0)) if rain else 0)
		w = ExplorationSkill.fish_weight(w, int(f["level"]))  # Old Fisher's Luck
		out.append([id, w])
	return out


## Pick the fish on the hook. Returns "" if nothing can bite here.
static func pick(spot: String, minute: int, season: String, rain: bool, rng: RandomNumberGenerator = null) -> String:
	var opts := biting(spot, minute, season, rain)
	var total := 0
	for o in opts:
		total += o[1]
	if total <= 0:
		return ""
	var r: int = (rng.randi_range(0, total - 1) if rng else randi_range(0, total - 1))
	for o in opts:
		r -= o[1]
		if r < 0:
			return o[0]
	return opts[-1][0]


## Put a caught fish in the bag. Returns true if it is the first of its kind.
static func add_catch(state: Dictionary, id: String) -> bool:
	var first: bool = int(state["caught"].get(id, 0)) == 0
	state["bag"][id] = int(state["bag"].get(id, 0)) + 1
	state["caught"][id] = int(state["caught"].get(id, 0)) + 1
	return first


## How many fish you have ever caught, all kinds together.
static func caught_total(state: Dictionary) -> int:
	var n := 0
	for k in state["caught"]:
		n += int(state["caught"][k])
	return n


static func bag_count(state: Dictionary) -> int:
	var n := 0
	for k in state["bag"]:
		n += int(state["bag"][k])
	return n


## Move every fish from the bag to the shipping bin. Returns how many.
static func ship_bag(state: Dictionary) -> int:
	var n := 0
	for k in state["bag"]:
		var q := int(state["bag"][k])
		if q > 0:
			state["bin"][k] = int(state["bin"].get(k, 0)) + q
			n += q
	state["bag"] = {}
	return n


## Overnight: pay for the fish in the bin and empty it. Appends "3 sunfish" lines to `sold`.
## Returns [gold earned, fish shipped].
static func payout(state: Dictionary, sold: Array) -> Array:
	var earn := 0
	var n := 0
	for k in state["bin"]:
		var q := int(state["bin"][k])
		if q > 0 and FISH.has(k):
			sold.append("%d %s" % [q, String(FISH[k]["name"]).to_lower()])
			earn += q * ExplorationSkill.fish_price(int(FISH[k]["sell"]))  # Angler's Pride
			n += q
	state["bin"] = {}
	return [earn, n]


## A short "what bites here now" hint for the player, e.g. "Pond Carp, Sunfish".
static func hint(spot: String, minute: int, season: String, rain: bool) -> String:
	var names: PackedStringArray = []
	for o in biting(spot, minute, season, rain):
		if int(FISH[o[0]]["weight"]) > 1:  # keep the rare ones a surprise
			names.append(FISH[o[0]]["name"])
	return ", ".join(names)
