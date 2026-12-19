## The farming skill tree: its perks (data) and their effects, plus the usage hooks that
## level farming. Farming levels by doing it: tilling, clearing, planting, watering,
## harvesting and shipping crops all give farming XP. See docs/SKILLS.md for the framework.
##
## Every effect is read at the moment of use through Skills.bonus(), so nothing here is saved.
class_name FarmingSkill
extends RefCounted

const SKILL := "farming"
const HINT := "Rises when you till, plant, water, harvest and ship crops."

## XP for each farming action. A harvest also adds the crop's grow days (a pumpkin is worth
## more than a radish). Shipping gives XP per crop when the bin pays out overnight.
const XP := {"till": 2, "clear": 1, "plant": 2, "water": 1, "harvest": 3, "ship": 1}

## col 0 = soil and stamina, col 1 = water and growth, col 2 = harvest and money.
## Row 0 needs skill level 1, row 1 level 3, row 2 level 6, the capstone level 10.
const PERKS := {
	"farm_light_hoe": {"name": "Light Hoe", "row": 0, "col": 0, "ranks": 1, "cost": 1, "min_level": 1,
		"requires": [], "effects": {"farm_till_energy": -1},
		"desc": "Tilling costs 1 energy instead of 2, and clearing withered plants is free."},
	"farm_steady_pour": {"name": "Steady Pour", "row": 0, "col": 1, "ranks": 2, "cost": 1, "min_level": 1,
		"requires": [], "effects": {"farm_free_pour": 0.25},
		"desc": "25% chance per rank that a watering costs no water and no energy."},
	"farm_green_thumb": {"name": "Green Thumb", "row": 0, "col": 2, "ranks": 2, "cost": 1, "min_level": 1,
		"requires": [], "effects": {"farm_extra_crop": 0.15},
		"desc": "15% chance per rank that a harvest gives an extra crop."},

	"farm_field_hand": {"name": "Field Hand", "row": 1, "col": 0, "ranks": 2, "cost": 1, "min_level": 3,
		"requires": ["farm_light_hoe"], "effects": {"farm_harvest_energy": 1},
		"desc": "Each harvest gives back 1 energy per rank."},
	"farm_wide_spray": {"name": "Wide Spray", "row": 1, "col": 1, "ranks": 1, "cost": 2, "min_level": 3,
		"requires": ["farm_steady_pour"], "effects": {"farm_wide_spray": 1},
		"desc": "Watering also waters the tilled tiles on either side, for the same water."},
	"farm_seed_saver": {"name": "Seed Saver", "row": 1, "col": 2, "ranks": 2, "cost": 1, "min_level": 3,
		"requires": ["farm_green_thumb"], "effects": {"farm_seed_back": 0.2},
		"desc": "20% chance per rank that a harvest gives back a seed."},

	"farm_morning_dew": {"name": "Morning Dew", "row": 2, "col": 0, "ranks": 1, "cost": 2, "min_level": 6,
		"requires": ["farm_field_hand"], "effects": {"farm_dew": 0.5},
		"desc": "Crops you forgot to water still have a 50% chance to grow overnight."},
	"farm_rich_soil": {"name": "Rich Soil", "row": 2, "col": 1, "ranks": 2, "cost": 2, "min_level": 6,
		"requires": ["farm_wide_spray"], "effects": {"farm_double_grow": 0.2},
		"desc": "20% chance per rank that a watered crop grows two days in one night."},
	"farm_market_savvy": {"name": "Market Savvy", "row": 2, "col": 2, "ranks": 2, "cost": 2, "min_level": 6,
		"requires": ["farm_seed_saver"], "effects": {"farm_price": 0.1},
		"desc": "Crops sell for 10% more per rank."},

	"farm_evergreen": {"name": "Evergreen", "row": 3, "col": 1, "ranks": 1, "cost": 3, "min_level": 10,
		"requires": ["farm_rich_soil"], "effects": {"farm_evergreen": 1},
		"desc": "Capstone: crops no longer wither when the season changes."},
}

## Tests set this to a number in [0, 1) so chance perks are predictable. -1 = real random.
static var roll_override := -1.0


static func _bonus(stat: String) -> float:
	return Skills.bonus(stat)


static func _roll(chance: float) -> bool:
	if chance <= 0.0:
		return false
	return (roll_override if roll_override >= 0.0 else randf()) < chance


static func _xp(amount: int, reason: String) -> void:
	if amount > 0:
		Skills.add_xp(SKILL, amount, reason)


# ---------- effects, read by the game's farming code ----------

## Energy for tilling (base 2) or clearing a withered plant (base 1).
static func till_cost(base: int) -> int:
	return maxi(0, base + int(_bonus("farm_till_energy")))


## Rolls Steady Pour: true means this watering costs no water and no energy.
static func free_pour() -> bool:
	return _roll(_bonus("farm_free_pour"))


## Sell price multiplier for item `k` (crops only).
static func price_mult(k: String) -> float:
	return 1.0 + _bonus("farm_price") if Game.CROPS.has(k) else 1.0


## Overnight: does an unwatered crop grow anyway?
static func dew() -> bool:
	return _roll(_bonus("farm_dew"))


## Overnight: how many days a watered crop grows (1, or 2 with Rich Soil).
static func growth() -> int:
	return 2 if _roll(_bonus("farm_double_grow")) else 1


## Season change: true keeps out-of-season crops alive.
static func evergreen() -> bool:
	return _bonus("farm_evergreen") > 0.0


# ---------- usage hooks: XP plus per-action perk effects ----------

static func on_till() -> void:
	_xp(XP["till"], "till")


static func on_clear() -> void:
	_xp(XP["clear"], "clear")


static func on_plant() -> void:
	_xp(XP["plant"], "plant")


## After the faced tile `c` is watered. Wide Spray also waters the tilled tiles beside it
## (perpendicular to `facing`, a unit Vector2i). Returns how many extra tiles got water.
static func on_water(c: Vector2i, facing: Vector2i) -> int:
	_xp(XP["water"], "water")
	if _bonus("farm_wide_spray") <= 0.0:
		return 0
	var side := Vector2i(facing.y, facing.x)
	var n := 0
	for t in [c + side, c - side]:
		var f = Game.field.get(Game.key(t))
		if f != null and not f["water"]:
			f["water"] = true
			n += 1
	return n


## A crop was just harvested (the base crop is already in the bag). Applies Green Thumb,
## Seed Saver and Field Hand and gives XP. Returns a note for the toast ("" if none).
static func on_harvest(crop: String) -> String:
	_xp(XP["harvest"] + int(Game.CROPS[crop]["days"]), "harvest")
	var notes: PackedStringArray = []
	if _roll(_bonus("farm_extra_crop")):
		Game.inv[crop] += 1
		notes.append("Bumper crop! +1")
	if _roll(_bonus("farm_seed_back")):
		Game.inv[crop + "_seed"] += 1
		notes.append("Saved a seed.")
		Game.rebuild_slots()
	var e := int(_bonus("farm_harvest_energy"))
	if e > 0:
		Game.energy = mini(Game.max_energy, Game.energy + e)
	return " ".join(notes)


## The bin paid out overnight for `crops` crops.
static func on_ship(crops: int) -> void:
	_xp(XP["ship"] * crops, "ship")
