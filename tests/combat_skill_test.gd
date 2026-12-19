## Combat skill tree: perk data, stats from perks, usage hooks, the training dummy, roll perks.
##   godot --headless --path . -s tests/combat_skill_test.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _xp(game) -> int:
	return int(game.skills["xp"])


## Give the combat tree enough level and points, then learn a perk for real.
func _learn(S, game, id: String) -> bool:
	game.skills["skills"]["combat"]["level"] = 10
	game.skills["points"]["combat"] = int(game.skills["points"]["combat"]) + 5
	return S.learn(id)


func _run() -> void:
	var game = root.get_node("Game")
	var S = load("res://scripts/skills.gd")
	var CS = load("res://scripts/skills/combat.gd")
	var Combat = load("res://scripts/combat.gd")
	var Areas = load("res://scripts/areas.gd")
	game.delete_save()
	game.new_game()
	Combat.reset()

	# ---- perk data fits the framework ----
	var tree: Array = S.tree("combat")
	check(tree.size() == 12, "12 combat perks registered (%d)" % tree.size())
	var cells := {}
	var ok := true
	for p in tree:
		ok = ok and String(p["id"]).begins_with("combat_") and p["row"] in [0, 1, 2, 3] and p["col"] in [0, 1, 2]
		cells[Vector2i(p["col"], p["row"])] = true
		for r in p["requires"]:
			ok = ok and S.perk(r)["skill"] == "combat" and S.perk(r)["row"] < p["row"]
		for e in p["effects"]:
			ok = ok and String(e).begins_with("combat_") and CS.BASE.has(String(e).substr(7))
	check(ok, "ids and stats prefixed, requirements sit above, every stat has a base value")
	check(cells.size() == 12, "one perk per grid cell (3 columns x 4 rows)")
	check(CS.HINT != "Coming soon.", "the tree has a hint")

	# ---- base stats ----
	check(is_equal_approx(CS.stat("damage_mult"), 1.0) and int(CS.stat("combo_max")) == 3, "base: x1 damage, 3-swing combo")
	check(CS.swing_energy() == 1 and CS.max_hearts(3) == 3, "base: swing costs 1 energy, no bonus hearts")

	# ---- combo and damage ----
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var steps := []
	for i in 4:
		steps.append(Combat.roll_damage(10, rng))
	check(steps[2]["step"] == 3 and steps[2]["finisher"] and steps[3]["step"] == 1, "third swing is the finisher, then the combo restarts")
	check(steps[2]["damage"] == (30 if steps[2]["crit"] else 15), "finisher does x1.5")

	# ---- training dummy: XP, energy, daily cap ----
	Combat.reset()
	var e0: int = game.energy
	var x0 := _xp(game)
	var r: Dictionary = Combat.bonk_dummy(rng)
	check(r["ok"] and r["damage"] > 0 and game.energy == e0 - 1, "a bonk lands and costs 1 energy")
	check(_xp(game) == x0 + 1, "a bonk gives 1 combat XP (counts toward player level)")
	var total := 1
	for i in 80:
		total += int(Combat.bonk_dummy(rng)["xp"])
	check(total == CS.DUMMY_XP_PER_DAY and CS.dummy_xp_left() == 0, "dummy XP is capped at %d a day (%d)" % [CS.DUMMY_XP_PER_DAY, total])
	check(S.skill_level("combat") == 2, "40 practice XP: combat level 2")
	game.day += 1
	check(CS.dummy_xp_left() == CS.DUMMY_XP_PER_DAY, "the cap resets the next day")
	game.energy = 0
	check(not Combat.bonk_dummy(rng)["ok"], "too tired to practise with no energy")
	game.energy = 100

	# ---- hooks for the future combat system ----
	x0 = _xp(game)
	CS.on_hit("slime", true, false)
	check(_xp(game) == x0 + 3, "a critical hit on a foe gives 3 XP")
	x0 = _xp(game)
	check(CS.on_defeat("slime")["heal"] == 0.0 and _xp(game) == x0 + 8, "beating a foe: 8 XP, no heal without perks")
	x0 = _xp(game)
	CS.on_dodge(true)
	check(_xp(game) == x0 + 5, "a perfect dodge gives 5 XP")
	var h: Dictionary = CS.on_hurt(1.0, 3.0)
	check(is_equal_approx(h["damage"], 1.0) and not h["saved"], "a hit does full damage without perks")

	# ---- perks, learned through the framework ----
	CS.primed_crit = false
	check(_learn(S, game, "combat_sturdy_swing") and _learn(S, game, "combat_sturdy_swing"), "learn Sturdy Swing twice (ranks)")
	check(is_equal_approx(CS.stat("damage_mult"), 1.2), "Sturdy Swing rank 2: x1.2 damage")
	check(not S.learn("combat_lucky_bonk"), "Lucky Bonk needs Combo Plus first")
	check(_learn(S, game, "combat_combo_plus") and int(CS.stat("combo_max")) == 4, "Combo Plus: 4-swing combo")
	for id in ["combat_patched_overalls", "combat_hearty_lunch", "combat_second_wind", "combat_second_chance",
			"combat_light_feet", "combat_perfect_timing", "combat_counter_roll", "combat_quick_recovery"]:
		check(_learn(S, game, id), "learn %s" % S.perk(id)["name"])
	check(CS.swing_energy() == 0 and CS.max_hearts(3) == 4, "Hearty Lunch: free practice, +1 heart")
	e0 = game.energy
	Combat.bonk_dummy(rng)
	check(game.energy == e0, "a free bonk costs no energy")
	check(is_equal_approx(CS.on_hurt(1.0, 3.0)["damage"], 0.9), "Patched Overalls: 10% less damage")
	h = CS.on_hurt(5.0, 2.0)
	check(h["saved"] and is_equal_approx(h["damage"], 1.5), "Second Chance: a knockout hit leaves half a heart")
	check(not CS.on_hurt(5.0, 2.0)["saved"], "Second Chance works once a day")
	check(CS.on_defeat("slime")["heal"] == 0.5, "Second Wind: beating a foe heals half a heart")
	check(CS.on_dodge(true)["counter"], "Counter Roll: a perfect dodge strikes back")
	Combat.reset()
	CS.on_dodge(true)
	rng.seed = 1
	check(Combat.roll_damage(10, rng)["crit"], "Perfect Timing: the swing after a perfect dodge is a critical")

	# ---- in the game: the dummy and the roll ----
	var spot := Vector2i(-1, -1)
	for o in Areas.OBJECTS["farm"]:
		if o[0] == "dummy":
			spot = Vector2i(o[1], o[2])
	check(spot != Vector2i(-1, -1), "the training dummy stands on the farm")
	game.day += 1
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.hud.close_dialog()
	check(main.world.object_at(spot).get("use", "") == "dummy", "the dummy is usable")
	main.player.place(spot + Vector2i(0, 1), "up")
	x0 = _xp(game)
	var kids: int = main.entities.get_child_count()
	main.act()
	check(_xp(game) > x0, "pressing Use at the dummy gives combat XP")
	check(main.entities.get_child_count() == kids + 1, "a damage number pops up")

	# Light Feet x1 + Quick Recovery: roll 15% farther, no cooldown after.
	var p = main.player
	p.place(Vector2i(20, 16), "right")
	for i in 3:
		await process_frame
	var x_start: float = p.px.x
	check(main.dodge(), "the player rolls")
	check(is_equal_approx(p.roll_reach, 1.15) and p.roll_cool_add < 0.0, "roll perks applied before the roll")
	while p.is_rolling():
		await process_frame
	var dist: float = p.px.x - x_start
	check(p.can_roll(), "Quick Recovery: can roll again at once (%.1f px rolled)" % dist)

	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
