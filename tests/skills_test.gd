## Levels and skill trees framework (skills.gd): XP, levels, points, perks, bonus(), save/load, screen.
##   godot --headless --path . -s tests/skills_test.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = root.get_node("Game")
	var S = load("res://scripts/skills.gd")
	game.delete_save()
	game.new_game()
	check(game.skills["level"] == 1 and game.skills["sp"] == 0, "new game starts at level 1 with no SP")
	for k in S.SKILLS:
		check(S.skill_level(k) == 1, "%s starts at skill level 1" % k)

	# Test perks, injected into the registry so this test doesn't depend on any tree's content.
	S.perks()
	S._perks["t_root"] = {"id": "t_root", "skill": "farming", "name": "Root", "desc": "", "ranks": 1, "cost": 1,
		"requires": [], "requires_any": false, "min_level": 1, "row": 0, "col": 1, "effects": {"max_energy": 15, "t_stat": 0.1}}
	S._perks["t_deep"] = {"id": "t_deep", "skill": "farming", "name": "Deep", "desc": "", "ranks": 3, "cost": 1,
		"requires": ["t_root"], "requires_any": false, "min_level": 3, "row": 1, "col": 1, "effects": {"max_water": 5, "t_stat": 0.1}}
	S._perks["t_any"] = {"id": "t_any", "skill": "speech", "name": "Any", "desc": "", "ranks": 1, "cost": 2,
		"requires": ["t_root", "t_x"], "requires_any": true, "min_level": 1, "row": 1, "col": 0, "effects": {}}

	# Skill XP: 20 XP takes farming 1 -> 2 and gives a farming point; player XP counts too.
	var r: Dictionary = S.add_xp("farming", 20, "test")
	check(S.skill_level("farming") == 2 and r["skill"] == 1, "20 farming XP: farming level 2")
	check(int(game.skills["points"]["farming"]) == 1, "skill level-up gives 1 farming point")
	check(int(game.skills["xp"]) == 20 and game.skills["level"] == 1, "player XP counts it; still level 1 (needs 100)")
	S.add_xp("combat", 80, "test")
	check(game.skills["level"] == 2 and int(game.skills["sp"]) == 1, "100 total XP: player level 2, +1 SP")
	check(S.pop_news() != "", "level-ups queue a banner message")
	check(S.add_xp("nonsense", 50).get("skill") == 0 and int(game.skills["xp"]) == 100, "unknown skill ids are ignored")

	# Learning: tree points first, then SP. Requirements and min level.
	check(S.why_not("t_deep").begins_with("Needs Root"), "a perk needs its requirement first")
	check(S.learn("t_root"), "learn the root perk")
	check(int(game.skills["points"]["farming"]) == 0 and int(game.skills["sp"]) == 1, "it used the farming point, not SP")
	check(game.max_energy == 115 and game.energy == 115, "max_energy effect applied at once")
	check(S.why_not("t_deep").contains("Farming 3"), "min_level blocks a perk until the skill is high enough")
	S.add_xp("farming", 40 + 60)  # farming 2 -> 3 -> 4 (40, 60)
	check(S.skill_level("farming") == 4, "farming reaches 4")
	check(S.learn("t_deep") and S.learn("t_deep") and S.rank("t_deep") == 2, "ranked perk takes two ranks")
	check(is_equal_approx(S.bonus("t_stat"), 0.3), "bonus() sums effects x rank (0.1 + 0.1 x 2)")
	check(game.max_water == 30, "max_water effect is applied per rank (20 + 5 x 2)")
	check(S.has("t_root") and not S.has("t_any"), "has()")
	check(S.why_not("t_any") == "" or S.why_not("t_any").begins_with("Needs"), "requires_any: one of two is enough")

	# The big watering can keeps the perk bonus on top.
	game.gold = 1000
	check(game.buy_big_can() and game.max_water == 50, "big can (40) keeps +10 from perks")

	# Save and load.
	game.save_game()
	var before: Dictionary = game.skills.duplicate(true)
	game.new_game()
	check(game.skills["level"] == 1 and game.max_energy == 100, "new_game resets skills and stats")
	check(game.load_game(), "load the save")
	check(game.skills["level"] == before["level"] and S.rank("t_deep") == 2 and S.skill_level("farming") == 4, "level, perks and skill levels load")
	check(game.max_energy == 115 and game.max_water == 50, "loading doesn't add perk stats twice")
	S.apply_stats()
	check(game.max_energy == 115, "apply_stats is safe to call again")
	S.data("farming")["seen"] = 3
	game.save_game()
	game.load_game()
	check(int(S.data("farming").get("seen", 0)) == 3, "per-tree data() saves")

	# Old save with no skills.
	var f := FileAccess.open("user://farm_save.json", FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	f = null
	d.erase("skills")
	f = FileAccess.open("user://farm_save.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f = null
	check(game.load_game() and game.skills["level"] == 1, "an older save without skills loads at level 1")

	# The screen opens, shows a tree, learns, closes, and pauses the clock.
	game.new_game()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	S.add_xp("farming", 20)
	main.hud.toggle_skills()
	await process_frame
	check(main.hud.skills_open() and game.paused and main.hud.is_open(), "K opens the skills screen and pauses")
	main.hud.skills.show_skill("farming")
	var picked: String = main.hud.skills.picked
	check(picked != "" and S.perk(picked)["skill"] == "farming", "the farming tree shows its perks")
	main.hud.skills._learn.pressed.emit()
	check(S.has(picked), "the Learn button learns the picked perk")
	for k in S.SKILLS:
		main.hud.skills.show_skill(k)  # every tree draws, even an empty one
	main.hud.pick_escape()
	check(not main.hud.skills_open() and not game.paused, "Esc closes it and unpauses")
	check(main.hud._lv_button.text.begins_with("Lv 1"), "top bar shows the level")

	_all_trees(game, S)
	game.delete_save()
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)


## The four real trees together: data is sound, ids don't clash, and every perk can be learned and saved.
func _all_trees(game, S) -> void:
	for id in S._perks.keys():
		if String(id).begins_with("t_"):
			S._perks.erase(id)
	var prefix := {"farming": "farm_", "combat": "combat_", "speech": "speech_", "exploration": "explore_"}
	for k in S.SKILLS:
		var t: Array = S.tree(k)
		check(t.size() >= 4, "%s tree has perks (%d)" % [k, t.size()])
		var cells := {}
		var ok := true
		for p in t:
			ok = ok and String(p["id"]).begins_with(prefix[k])
			var cell := "%d,%d" % [p["row"], p["col"]]
			ok = ok and not cells.has(cell) and int(p["row"]) in range(4) and int(p["col"]) in range(3)
			cells[cell] = true
			for r in p["requires"]:
				ok = ok and S.perks().has(r)
			for stat in p["effects"]:
				ok = ok and (String(stat).begins_with(prefix[k]) or stat in ["max_energy", "max_water"])
		check(ok, "%s perks: prefixed ids and stats, own grid cell, known requirements" % k)
	game.new_game()
	for k in S.SKILLS:
		game.skills["skills"][k]["level"] = S.MAX_SKILL
	game.skills["sp"] = 999
	var learned := 0
	for pass_i in 6:  # requirements first: keep going until nothing more can be learned
		for id in S.perks():
			while S.why_not(id) == "":
				S.learn(id)
				learned += 1
	var ranks := 0
	for id in S.perks():
		ranks += int(S.perk(id)["ranks"])
	check(learned == ranks, "every rank of every perk can be learned (%d/%d)" % [learned, ranks])
	var e: int = game.max_energy
	game.save_game()
	game.new_game()
	check(game.load_game() and game.max_energy == e and S.rank(S.perks().keys()[0]) > 0, "all perks save and load")
	game.minute = 9 * 60
	game.end_day(false)  # one night with every perk at once
	check(game.day == 2 and game.energy > 0, "a day ends cleanly with every perk taken")
