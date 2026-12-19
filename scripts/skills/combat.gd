## The combat skill tree: perk data plus this tree's hooks. Owned by the combat-tree thread.
## Format and API: demo/docs/SKILLS.md. The framework (skills.gd) reads PERKS and HINT.
##
## There are no foes yet. Combat XP comes from the training dummy on the farm (scripts/combat.gd)
## today; the hooks below are what a future combat system calls, so the tree keeps working then.
##
## Hooks (all static, safe to call any time):
##   CombatSkill.on_hit(target_kind, crit, finisher)  a swing landed on a foe
##   CombatSkill.on_defeat(target_kind, boss)         a foe was beaten     -> {"heal": hearts}
##   CombatSkill.on_hurt(raw_damage, hearts_left)     the player was hit   -> {"damage", "saved"}
##   CombatSkill.on_dodge(perfect)                    a roll avoided a hit -> {"counter": bool}
## Stats: CombatSkill.stat("damage_mult") = BASE value + Skills.bonus("combat_damage_mult").
class_name CombatSkill
extends RefCounted

## One line under the tree on the skills screen: how this skill levels up.
const HINT := "Rises when you fight. For now, practise on the straw dummy by the farmhouse (up to 40 XP a day)."

## XP per use (budget in SKILLS.md: ordinary 1-5, big moments 10-25).
const XP := {
	"dummy": 1,           # one bonk on the practice dummy
	"hit": 2,             # a swing that lands on a foe
	"crit": 1,            # extra for a critical hit
	"finisher": 2,        # extra for the last swing of a combo
	"defeat": 8,          # a foe beaten
	"defeat_boss": 25,    # a boss beaten
	"hurt": 1,            # taking a hit teaches you something too
	"dodge": 2,           # rolling out of an attack
	"perfect_dodge": 5,   # rolling at the very last moment
}
const DUMMY_XP_PER_DAY := 40

## Every combat stat with its value before perks. Perk effects use the same names with "combat_"
## in front (e.g. "combat_damage_mult": 0.1). (future) = read by the combat system once foes exist.
const BASE := {
	"damage_mult": 1.0,         # x damage of every swing
	"crit_chance": 0.05,        # chance a swing is a critical (x2 damage)
	"combo_max": 3,             # swings in a full combo; the last one is the finisher
	"finisher_mult": 1.5,       # x damage of the finisher
	"finisher_sweep": 0,        # 1 = the finisher spins and hits every foe around you (future)
	"swing_energy": 1,          # energy one practice swing costs
	"roll_reach": 1.0,          # x dodge roll length
	"roll_cooldown": 0.0,       # + seconds added to the roll's cooldown (walker.ROLL_COOLDOWN)
	"perfect_window": 0.12,     # seconds before a hit that count as a perfect dodge (future)
	"perfect_crit": 0,          # 1 = the swing after a perfect dodge is always a critical
	"counter_strike": 0,        # 1 = a perfect dodge strikes back for free (future)
	"damage_taken_mult": 1.0,   # x damage you take (future)
	"bonus_hearts": 0,          # extra max hearts (future)
	"defeat_heal": 0.0,         # hearts healed when you beat a foe (future)
	"second_chance": 0,         # 1 = once a day, a knockout hit leaves you at half a heart (future)
	"drop_luck": 0.0,           # + chance of an extra drop from a foe (future)
	"scan": 0,                  # 1 = see foes' health bars (future)
}

## Three columns: Blade (hit harder), Roll (the dodge roll), Heart (stay on your feet).
## perk id -> {name, desc, row, col, ranks, cost, requires, requires_any, min_level, effects}
const PERKS := {
	# ---- Blade ----
	"combat_sturdy_swing": {
		"name": "Sturdy Swing", "desc": "Swings hit 10% harder per rank.",
		"row": 0, "col": 0, "ranks": 3, "cost": 1, "min_level": 1,
		"effects": {"combat_damage_mult": 0.1},
	},
	"combat_combo_plus": {
		"name": "Combo Plus", "desc": "One more swing in every combo before the finisher.",
		"row": 1, "col": 0, "cost": 1, "min_level": 3, "requires": ["combat_sturdy_swing"],
		"effects": {"combat_combo_max": 1},
	},
	"combat_lucky_bonk": {
		"name": "Lucky Bonk", "desc": "+10% critical chance. Foes drop extra loot more often.",
		"row": 2, "col": 0, "cost": 2, "min_level": 5, "requires": ["combat_combo_plus"],
		"effects": {"combat_crit_chance": 0.1, "combat_drop_luck": 0.25},
	},
	"combat_finishing_flourish": {
		"name": "Finishing Flourish", "desc": "Your finisher spins, hitting every foe around you for 50% more.",
		"row": 3, "col": 0, "cost": 3, "min_level": 8, "requires": ["combat_lucky_bonk"],
		"effects": {"combat_finisher_sweep": 1, "combat_finisher_mult": 0.5},
	},
	# ---- Roll ----
	"combat_light_feet": {
		"name": "Light Feet", "desc": "Your dodge roll goes 15% farther per rank.",
		"row": 0, "col": 1, "ranks": 2, "cost": 1, "min_level": 1,
		"effects": {"combat_roll_reach": 0.15},
	},
	"combat_perfect_timing": {
		"name": "Perfect Timing", "desc": "Perfect dodges are easier, and the swing after one is always a critical.",
		"row": 1, "col": 1, "cost": 1, "min_level": 3, "requires": ["combat_light_feet"],
		"effects": {"combat_perfect_window": 0.08, "combat_perfect_crit": 1},
	},
	"combat_counter_roll": {
		"name": "Counter Roll", "desc": "A perfect dodge strikes back at the foe for free.",
		"row": 2, "col": 1, "cost": 2, "min_level": 5, "requires": ["combat_perfect_timing"],
		"effects": {"combat_counter_strike": 1},
	},
	"combat_quick_recovery": {
		"name": "Quick Recovery", "desc": "Roll again the moment you land, with no pause.",
		"row": 3, "col": 1, "cost": 3, "min_level": 8, "requires": ["combat_counter_roll"],
		"effects": {"combat_roll_cooldown": -1.0},
	},
	# ---- Heart ----
	"combat_patched_overalls": {
		"name": "Patched Overalls", "desc": "Take 10% less damage per rank.",
		"row": 0, "col": 2, "ranks": 2, "cost": 1, "min_level": 1,
		"effects": {"combat_damage_taken_mult": -0.1},
	},
	"combat_hearty_lunch": {
		"name": "Hearty Lunch", "desc": "+1 max heart, and practice swings cost no energy.",
		"row": 1, "col": 2, "cost": 1, "min_level": 3, "requires": ["combat_patched_overalls"],
		"effects": {"combat_bonus_hearts": 1, "combat_swing_energy": -1},
	},
	"combat_second_wind": {
		"name": "Second Wind", "desc": "Beating a foe heals half a heart, and you can see foes' health.",
		"row": 2, "col": 2, "cost": 2, "min_level": 5, "requires": ["combat_hearty_lunch"],
		"effects": {"combat_defeat_heal": 0.5, "combat_scan": 1},
	},
	"combat_second_chance": {
		"name": "Second Chance", "desc": "Once a day, a hit that would knock you out leaves you at half a heart.",
		"row": 3, "col": 2, "cost": 3, "min_level": 8, "requires": ["combat_second_wind"],
		"effects": {"combat_second_chance": 1},
	},
}

## The swing after a perfect dodge is a sure critical (Perfect Timing). Not saved: it lasts seconds.
static var primed_crit := false


## BASE[key] plus every taken perk's "combat_<key>" effect.
static func stat(key: String) -> float:
	return float(BASE.get(key, 0)) + Skills.bonus("combat_" + key)


static func swing_energy() -> int:
	return maxi(0, int(stat("swing_energy")))


static func max_hearts(base: int) -> int:
	return base + int(stat("bonus_hearts"))


static func _game() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Game")


## Saved per-day counters (dummy XP, Second Chance) in the framework's free storage.
static func _day_data() -> Dictionary:
	var d := Skills.data("combat")
	var today: int = _game().day
	if int(d.get("day", -1)) != today:
		d["day"] = today
		d["dummy_xp"] = 0
		d["second_chance_used"] = false
	return d


static func dummy_xp_left() -> int:
	return DUMMY_XP_PER_DAY - int(_day_data()["dummy_xp"])


## Practice XP from the dummy, capped per day. Returns the XP actually given.
static func on_practice(finisher: bool) -> int:
	var d := _day_data()
	var xp := mini(int(XP["dummy"]) + (int(XP["finisher"]) if finisher else 0), dummy_xp_left())
	if xp <= 0:
		return 0
	d["dummy_xp"] = int(d["dummy_xp"]) + xp
	Skills.add_xp("combat", xp, "dummy")
	return xp


# ---------- hooks for the future combat system ----------

static func on_hit(_target_kind: String, crit := false, finisher := false) -> void:
	Skills.add_xp("combat", int(XP["hit"]) + (int(XP["crit"]) if crit else 0) + (int(XP["finisher"]) if finisher else 0), "hit")


## A foe was beaten. Returns what the combat system should apply: {"heal": hearts}.
static func on_defeat(_target_kind: String, boss := false) -> Dictionary:
	Skills.add_xp("combat", int(XP["defeat_boss"] if boss else XP["defeat"]), "defeat")
	return {"heal": stat("defeat_heal")}


## The player was hit for raw_damage hearts, with hearts_left before the hit.
## Returns {"damage": after perks, "saved": true if Second Chance kept you standing}.
static func on_hurt(raw_damage: float, hearts_left := 999.0) -> Dictionary:
	Skills.add_xp("combat", int(XP["hurt"]), "hurt")
	var dmg := raw_damage * maxf(0.1, stat("damage_taken_mult"))
	var d := _day_data()
	if dmg >= hearts_left and stat("second_chance") > 0 and not bool(d["second_chance_used"]):
		d["second_chance_used"] = true
		_game().toast.emit("Second Chance! You stay on your feet.")
		return {"damage": maxf(0.0, hearts_left - 0.5), "saved": true}
	return {"damage": dmg, "saved": false}


## The dodge roll avoided an attack. Returns {"counter": true} if the player strikes back for free.
static func on_dodge(perfect := false) -> Dictionary:
	Skills.add_xp("combat", int(XP["perfect_dodge"] if perfect else XP["dodge"]), "dodge")
	if perfect and stat("perfect_crit") > 0:
		primed_crit = true
	return {"counter": perfect and stat("counter_strike") > 0}


## main.dodge() calls this right before a roll starts: perks change its length and cooldown.
static func tune_roll(w) -> void:
	w.roll_reach = stat("roll_reach")
	w.roll_cool_add = stat("roll_cooldown")
