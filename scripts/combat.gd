## Practice combat: the straw training dummy on the farm, plus the combo / damage maths a
## future combat system can reuse. Perks and XP hooks live in scripts/skills/combat.gd (CombatSkill).
##
## Use (E / tap) next to the dummy = one swing. Swings within COMBO_GAP seconds chain into a combo;
## the last swing (CombatSkill.stat("combo_max")) is the finisher. A damage number pops up,
## Kingdom Hearts style, and the dummy wobbles. Practice gives combat XP, capped per day.
class_name Combat
extends RefCounted

const DUMMY_DAMAGE := 10     # base damage of one practice swing (only shown as a number)
const COMBO_GAP := 1.2       # seconds between swings that still count as one combo

## Combo state. Not saved: it only lasts a second or two.
static var _combo := 0
static var _last_swing_ms := -100000


## Advance the combo for a swing made now. Returns {"step": 1.., "finisher": bool}.
static func next_combo_step() -> Dictionary:
	var now := Time.get_ticks_msec()
	var full := int(CombatSkill.stat("combo_max"))
	if now - _last_swing_ms > int(COMBO_GAP * 1000) or _combo >= full:
		_combo = 0
	_combo += 1
	_last_swing_ms = now
	return {"step": _combo, "finisher": _combo >= full}


## One swing's damage with perks, crits and the finisher. Returns {"damage", "crit", "finisher", "step"}.
static func roll_damage(base: float, rng: RandomNumberGenerator = null) -> Dictionary:
	var c := next_combo_step()
	var r := rng.randf() if rng else randf()
	var crit := CombatSkill.primed_crit or r < CombatSkill.stat("crit_chance")
	CombatSkill.primed_crit = false
	var d := base * CombatSkill.stat("damage_mult") * Smithing.weapon_mult()  # upgraded weapon (smithing.gd)
	if c["finisher"]:
		d *= CombatSkill.stat("finisher_mult")
	if crit:
		d *= 2.0
	return {"damage": int(round(d)), "crit": crit, "finisher": c["finisher"], "step": c["step"]}


## One swing at the training dummy. Costs swing energy, gives capped combat XP.
## Returns {"ok", "damage", "crit", "finisher", "step", "xp", "msg"}; msg is a toast ("" = none).
static func bonk_dummy(rng: RandomNumberGenerator = null) -> Dictionary:
	var out := {"ok": false, "damage": 0, "crit": false, "finisher": false, "step": 0, "xp": 0, "msg": ""}
	var g = (Engine.get_main_loop() as SceneTree).root.get_node("Game")
	var cost := CombatSkill.swing_energy()
	if cost > 0 and not g.spend(cost):
		return out
	var had := CombatSkill.dummy_xp_left()
	out.merge(roll_damage(DUMMY_DAMAGE, rng), true)
	out["ok"] = true
	out["xp"] = CombatSkill.on_practice(out["finisher"])
	if had > 0 and CombatSkill.dummy_xp_left() <= 0:
		out["msg"] = "You've learned all the dummy can teach you today."
	elif out["finisher"]:
		out["msg"] = "Finisher! The dummy spins around."
	elif out["crit"]:
		out["msg"] = "Critical bonk!"
	return out


## Floating damage number over a spot in the world.
static func popup(parent: Node, at: Vector2, text: String, color := Color(1, 1, 1)) -> void:
	var l := Label.new()
	l.text = text
	l.z_index = 50
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.23, 0.16, 0.13))
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_font_size_override("font_size", 10)
	l.position = at + Vector2(-8, -30)
	parent.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 14, 0.6).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.25)
	tw.tween_callback(l.queue_free)


static func reset() -> void:
	_combo = 0
	_last_swing_ms = -100000
	CombatSkill.primed_crit = false
