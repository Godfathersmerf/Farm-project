## Quest tracker (scripts/quests.gd): data for the four lines, gating, offers through the talk menu, progress
## from Game.notify and state checks, rewards and unlocks, closing scenes, story facts, save/load, the quest
## log (J) and the debug commands.
##   godot --headless --path . -s tests/quests_test.gd
extends SceneTree

var fails := 0
var game
var main
var Q
var H
var story
var events := []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = root.get_node("Game")
	story = root.get_node("Story")
	game.delete_save()
	game.new_game()
	game.rain = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.hud.close_dialog()
	Q = load("res://scripts/quests.gd")
	H = load("res://scripts/hooks.gd")
	game.event.connect(func(n, d): events.append([n, d]))

	_test_data()
	_test_gating()
	_test_cook_1()
	_test_delver()
	_test_cook_more()
	_test_smith_and_save()
	_test_politician()
	_test_story_and_log()
	_test_debug()
	game.delete_save()
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit()


func _level(skill: String, lv: int) -> void:
	game.skills["skills"][skill]["level"] = lv


func _labels() -> Array:
	var out := []
	for c in main.hud._choices:
		out.append(String(c["label"]))
	return out


func _pick_label(prefix: String) -> bool:
	var ch: Array = main.hud._choices
	for i in ch.size():
		if String(ch[i]["label"]).begins_with(prefix):
			main.hud.pick(i)
			return true
	return false


func _choice(who: String, prefix: String) -> Dictionary:
	for c in H.talk_choices(who):
		if String(c["label"]).begins_with(prefix):
			return c
	return {}


func _had_event(name: String, key: String = "", val = null) -> bool:
	for e in events:
		if e[0] == name and (key == "" or str(e[1].get(key)) == str(val)):
			return true
	return false


func _reset_ui() -> void:
	Q.st()["queue"].clear()
	main.hud.close_dialog()
	main.folk.talking = ""


# ---------- data ----------

func _test_data() -> void:
	check(H.script_of("quests") != null, "quests.gd loads through hooks")
	var types := ["have", "give", "talk", "visit", "cook", "eat", "catch", "craft", "reach_floor", "clear_floor", "ship",
		"friendship", "learn_fact", "host", "post_bounty", "bounty_done", "upgrade", "order", "approval", "flag", "skill",
		"unlocked", "event"]
	var ok := true
	for line in Q.ORDER:
		var chs: Array = Q.LINES[line]["chapters"]
		if chs.size() != 5:
			ok = false
		for c in chs:
			for o in c["objectives"]:
				if not types.has(o["type"]) or String(o.get("text", "")) == "":
					ok = false
					print("  bad objective in %s: %s" % [line, o])
			if not c.has("done") or not c.has("hook") or not c.has("rewards"):
				ok = false
	check(ok, "4 lines x 5 chapters, every objective a known type with text")
	check(Q.all_unlocks() == ["cook_minigame", "fillet", "buff_meals", "catering", "head_chef",
		"ore_map", "lantern", "deep_stairs", "map_selling", "delver_done",
		"forge", "smelting", "sprinklers", "order_board", "masterwork",
		"rumor_view", "social_web", "brokering", "town_board", "mayor"], "chapter rewards are the BUILD_PLAN unlock ids, in order")
	var lv := []
	for c in Q.LINES["cook"]["chapters"]:
		lv.append(int(c["gate"]["level"]))
	check(lv == [6, 6, 8, 8, 10], "cook gates: Farming 6, 6, 8, 8, 10")
	lv = []
	for line in ["delver", "smith", "politician"]:
		for c in Q.LINES[line]["chapters"]:
			lv.append(int(c["gate"]["level"]))
	check(lv == [3, 3, 6, 6, 10, 3, 3, 6, 6, 10, 3, 3, 6, 6, 10], "other lines: lead skill 3, 3, 6, 6, 10")
	for e in ["unlocked", "chapter_done", "line_done", "fact_learned"]:
		check(H.EVENTS.has(e), "Hooks.EVENTS has %s" % e)


# ---------- gating and the first chapter ----------

func _test_gating() -> void:
	check(Q.available("cook") == 0, "cook is locked at Farming 1")
	check(" ".join(PackedStringArray(Q.gate_problems("cook", 1))).contains("Farming 6"), "the lock says it needs Farming 6")
	check(_choice("mira", "Quest:").is_empty(), "Mira offers nothing yet")
	_level("farming", 6)
	check(Q.available("cook") == 1, "Farming 6 opens cook chapter 1")
	check(Q.active("cook") == 0, "a chapter with a giver doesn't start by itself")
	check(_choice("bram", "Quest: Mira").is_empty(), "Bram doesn't offer Mira's chapter")
	check(Q.available("cook") == 1 and Q.gate_problems("cook", 2).size() > 0, "chapter 2 waits for chapter 1")


func _test_cook_1() -> void:
	main.folk.talk("mira")
	check(main.hud.is_open() and _labels().has("Quest: Mira's kitchen"), "Mira's talk menu offers the quest")
	check(_labels().back() == "Goodbye", "Goodbye stays last")
	_pick_label("Quest: Mira's kitchen")
	check(_labels() == ["I'll do it", "Not now"], "the offer shows the hook with accept / not now")
	_pick_label("Not now")
	check(Q.active("cook") == 0 and _labels().has("Quest: Mira's kitchen"), "not now: back in Mira's menu, still offered")
	_pick_label("Quest: Mira's kitchen")
	_pick_label("I'll do it")
	check(Q.active("cook") == 1, "accepting starts cook chapter 1")
	check(main.hud.is_open() and _labels().back() == "Goodbye", "and returns to Mira's menu")
	_reset_ui()

	game.notify("cooked", {"dish": "dish_soup", "quality": 0})
	game.notify("cooked", {"dish": "dish_soup", "quality": 0})
	var o: Dictionary = Q.chapter("cook", 1)["objectives"][0]
	check(Q.progress(o, Q._prog("cook")[0]) == 2, "cooked events count (2/3)")
	game.notify("cooked", {"dish": "dish_bread", "quality": 1})
	check(Q.met(o, Q._prog("cook")[0]), "3 dishes cooked")
	check(_choice("mira", "Quest: Bring").is_empty(), "no hand-over without a dish")
	game.inv["dish_soup"] = 2
	var c := _choice("mira", "Quest: Bring")
	check(not c.is_empty(), "with a dish, Mira's menu has the hand-over")
	var f0: int = game.memory_of("mira").friendship
	var rumors0: int = game.rumors.size()
	events.clear()
	c["fn"].call()
	check(int(game.inv["dish_soup"]) == 1, "hand-over takes just the one dish needed")
	check(Q.done_count("cook") == 1 and Q.active("cook") == 0, "chapter 1 complete")
	check(H.unlocked("cook_minigame"), "unlock cook_minigame set")
	check(_had_event("unlocked", "id", "cook_minigame"), "unlocked event fired")
	check(_had_event("chapter_done", "line", "cook"), "chapter_done {line, n} fired")
	check(game.memory_of("mira").friendship == f0 + 5, "friendship Mira +5")
	check(story.flags.has("cook_1"), "story flag cook_1 set")
	check(String(game.folk["mira"]["log"][0]["text"]).contains("helped in the kitchen"), "Mira remembers it")
	check(game.rumors.size() == rumors0 + 1 and String(game.rumors[-1]["news"]).contains("cooked at the bakery"), "Mira starts gossip")
	check(Q.st()["queue"].size() == 1, "closing scene queued")
	main.hud.close_dialog()
	main.folk.talking = ""
	Q._tick()
	check(main.hud.is_open() and String(main.hud._dlg_title.text).contains("Mira's kitchen"), "closing scene shows when nothing else is open")
	main.hud.pick(0)
	check(not main.hud.is_open() and Q.st()["queue"].is_empty(), "closing scene closes and leaves the queue")
	check(Q.available("cook") == 2, "chapter 2 is available at Farming 6")


# ---------- delver: ordering, state latches, auto-start ----------

func _test_delver() -> void:
	_level("exploration", 3)
	var c := _choice("bram", "Quest: Down the ladder")
	check(not c.is_empty(), "Bram offers delver chapter 1 at Exploration 3")
	c["fn"].call()
	_pick_label("I'll do it")
	check(Q.active("delver") == 1, "delver 1 started")
	_reset_ui()
	game.notify("talked", {"who": "bram"})
	check(not Q.met(Q.chapter("delver", 1)["objectives"][1], Q._prog("delver")[1]), "talking to Bram first doesn't count (after)")
	game.notify("area_entered", {"area": "cave2"})
	check(Q.progress(Q.chapter("delver", 1)["objectives"][0], Q._prog("delver")[0]) == 2, "floor 2 reached: 2/3")
	game.notify("area_entered", {"area": "cave3"})
	check(int(Q.st()["deepest"]) == 3, "deepest floor tracked")
	game.notify("talked", {"who": "bram"})
	check(Q.done_count("delver") == 1 and H.unlocked("ore_map"), "reach floor 3 then talk to Bram: ore_map")

	Q.start("delver", 2)
	game.inv["sunflower"] = 5
	Q._check()
	game.inv["sunflower"] = 0  # pressed into oil
	game.notify("crafted", {"item": "lantern_oil"})
	game.notify("lantern_lit", {})
	check(Q.met(Q.chapter("delver", 2)["objectives"][0], Q._prog("delver")[0]), "have(sunflower, 5) stays met after they're used")
	check(Q.active("delver") == 2, "not done before floor 5")
	game.notify("area_entered", {"area": "cave5"})
	check(H.unlocked("lantern") and Q.done_count("delver") == 2, "lantern chapter done")
	check(Q.active("delver") == 0, "delver 3 waits for Exploration 6")
	_level("exploration", 6)
	Q._check()
	check(Q.active("delver") == 3, "giver-less delver 3 starts by itself at Exploration 6")
	game.notify("floor_cleared", {"floor": 4})
	check(Q.active("delver") == 3, "clearing floor 4 isn't the guarded floor")
	game.notify("floor_cleared", {"floor": 5})
	check(H.unlocked("deep_stairs") and story.flags.has("delver_3"), "clearing floor 5: deep_stairs")
	check(Q.available("delver") == 4, "delver 4 offered next (Juniper)")
	check(not _choice("juniper", "Quest: Maps for sale").is_empty(), "Juniper's menu has it")
	_reset_ui()


# ---------- cook: quality, different dishes, fed, season gate, choices ----------

func _test_cook_more() -> void:
	Q.start("cook", 2)
	game.notify("fish_caught", {"fish": "carp", "level": 1})
	check(Q.progress(Q.chapter("cook", 2)["objectives"][0], Q._prog("cook")[0]) == 0, "pond carp isn't a river fish")
	game.notify("fish_caught", {"fish": "chub", "level": 1})
	game.notify("fish_caught", {"fish": "trout", "level": 2})
	check(Q.met(Q.chapter("cook", 2)["objectives"][0], Q._prog("cook")[0]), "2 river fish")
	game.notify("cooked", {"dish": "dish_fish_stew", "quality": 0})
	game.inv["dish_fish_stew"] = 1
	_choice("bram", "Quest: Bring Bram")["fn"].call()
	check(Q.done_count("cook") == 2 and H.unlocked("fillet"), "fish stew for Bram: fillet")
	_reset_ui()

	_level("farming", 8)
	main.talk()
	check(_labels().has("Quest: Food for the mine"), "Juniper's own talk menu offers cook 3")
	_pick_label("Quest: Food for the mine")
	_pick_label("I'll do it")
	check(Q.active("cook") == 3, "cook 3 started from Juniper")
	_reset_ui()
	game.notify("cooked", {"dish": "dish_packed_lunch", "quality": 0})
	check(Q.progress(Q.chapter("cook", 3)["objectives"][0], Q._prog("cook")[0]) == 0, "a normal-quality lunch isn't silver")
	game.notify("cooked", {"dish": "dish_packed_lunch", "quality": 1})
	game.notify("floor_cleared", {"floor": 1})
	check(Q.active("cook") == 3, "clearing a floor before eating doesn't count")
	Q.st()["ate_day"] = game.day - 1
	game.notify("ate", {"dish": "dish_packed_lunch"})
	check(int(Q.st()["ate_day"]) == game.day, "eating is remembered for the day")
	game.notify("floor_cleared", {"floor": 2})
	check(H.unlocked("buff_meals"), "eat, then clear a floor: buff meals")

	game.day = 8  # summer
	check(" ".join(PackedStringArray(Q.gate_problems("cook", 4))).contains("Spring"), "festival chapter only in spring")
	check(Q.available("cook") == 0, "so it isn't offered in summer")
	game.day = 1
	check(Q.available("cook") == 4, "spring: offered")
	Q.start("cook", 4)
	for i in 3:
		game.notify("cooked", {"dish": "dish_a", "quality": 2})
	var o: Dictionary = Q.chapter("cook", 4)["objectives"][0]
	check(Q.progress(o, Q._prog("cook")[0]) == 1, "the same dish 3 times counts once (different)")
	for d in ["dish_b", "dish_c", "dish_d"]:
		game.notify("cooked", {"dish": d, "quality": 1})
	check(Q.met(o, Q._prog("cook")[0]), "4 different silver dishes")
	game.notify("catered", {"event": "harvest_supper"})
	check(Q.active("cook") == 4, "the wrong event isn't the festival")
	var f0: int = game.memory_of("wren").friendship
	game.notify("catered", {"event": "flower_festival"})
	check(H.unlocked("catering") and game.memory_of("wren").friendship == f0 + 3, "festival: catering, everyone +3")
	Q.st()["queue"] = [["cook", 4]]
	main.hud.close_dialog()
	Q._tick()
	check(_labels() == ["Cook everyone's favorite", "Cook something new"], "the festival scene offers its choice")
	_pick_label("Cook something new")
	check(story.flags.has("cook_new_recipe") and not main.hud.is_open(), "the choice sets its flag and closes")
	_reset_ui()


# ---------- smith: hand-over with alternatives; save and load ----------

func _test_smith_and_save() -> void:
	_level("combat", 3)
	Q.start("smith", 1)
	game.inv["wood"] = 12
	game.inv["copper"] = 3
	game.inv["iron"] = 1
	_choice("bram", "Quest: Bring Bram 10 wood")["fn"].call()
	check(int(game.inv["wood"]) == 2, "10 wood handed over")
	_choice("bram", "Quest: Bring Bram 5 ore")["fn"].call()
	check(int(game.inv["copper"]) == 0 and int(game.inv["iron"]) == 0, "copper and iron both count as ore")
	check(Q.active("smith") == 1, "4 of 5 ore isn't enough")
	game.inv["iron"] = 3
	_choice("bram", "Quest: Bring Bram 5 ore")["fn"].call()
	check(int(game.inv["iron"]) == 2 and H.unlocked("forge"), "the last ore: forge unlocked, extra ore kept")
	_reset_ui()

	Q.start("smith", 2)
	game.notify("smelted", {"bar": "copper_bar", "n": 4})
	game.notify("smelted", {"bar": "iron_bar", "n": 2})
	check(Q.progress(Q.chapter("smith", 2)["objectives"][0], Q._prog("smith")[0]) == 2, "smelted iron bars count by n")
	game.save_game()
	game.new_game()
	check(not H.unlocked("forge") and Q.done_count("smith") == 0, "new game clears quests")
	check(game.load_game(), "save loads")
	check(H.unlocked("forge") and H.unlocked("lantern") and Q.done_count("cook") == 4, "unlocks and done chapters load")
	check(Q.active("smith") == 2 and Q.progress(Q.chapter("smith", 2)["objectives"][0], Q._prog("smith")[0]) == 2, "active chapter and its progress load")
	check(int(Q.st()["deepest"]) == 5, "deepest floor loads")
	_level("combat", 3)
	game.notify("smelted", {"bar": "iron_bar", "n": 3})
	game.notify("upgraded", {"tool": "hoe", "level": 2})
	check(Q.active("smith") == 2, "a hoe upgrade isn't the pickaxe or axe")
	game.notify("upgraded", {"tool": "axe", "level": 2})
	check(H.unlocked("smelting"), "after loading, progress carries on to the end")
	_reset_ui()


# ---------- politician: visits, everyone, wants, approval, event match ----------

func _test_politician() -> void:
	_level("speech", 3)
	var c := _choice("wren", "Quest: The mail route")
	check(not c.is_empty(), "Wren offers the mail route at Speech 3")
	c["fn"].call()
	_pick_label("I'll do it")
	_reset_ui()
	var o: Dictionary = Q.chapter("politician", 1)["objectives"][0]
	main.player.tile = Vector2i(7, 3)  # the farmyard
	Q._tick()
	main.player.tile = Vector2i(14, 4)  # the stall
	Q._tick()
	check(Q.progress(o, Q._prog("politician")[0]) == 2, "standing in route stops counts them (2/5)")
	game.day += 1
	check(Q.progress(o, Q._prog("politician")[0]) == 0, "a new day starts the route again")
	main.player.tile = Vector2i(7, 3)
	Q._tick()
	main.player.tile = Vector2i(14, 4)
	Q._tick()
	main.player.tile = Vector2i(13, 10)  # pond
	Q._tick()
	main.go_to_area("town", Vector2i(28, 11))
	main.player.tile = Vector2i(28, 11)
	Q._tick()
	main.player.tile = Vector2i(20, 17)
	Q._tick()
	check(Q.met(o, Q._prog("politician")[0]), "all 5 route stops in one day")
	for who in ["juniper", "mira", "bram"]:
		game.notify("talked", {"who": who})
	check(Q.active("politician") == 1, "3 of 4 villagers isn't everyone")
	game.notify("talked", {"who": "wren"})
	check(H.unlocked("rumor_view"), "route + everyone: rumor_view")
	_reset_ui()

	Q.start("politician", 2)
	var ask := _choice("mira", "Ask what Mira wants")
	check(not ask.is_empty(), "Mira can be asked what she wants")
	ask["fn"].call()
	check(_choice("mira", "Ask what").is_empty(), "asked once, the choice goes")
	check(String(game.folk["mira"]["log"][0]["kind"]) == "want", "Mira remembers being asked")
	check(_had_event("fact_learned", "who", "mira"), "fact_learned fires (for social.gd)")
	game.notify("fact_learned", {"who": "bram", "kind": "want"})
	for who in ["juniper", "wren"]:
		_choice(who, "Ask what")["fn"].call()
	check(H.unlocked("social_web"), "every want learned: social_web")
	_reset_ui()

	_level("speech", 10)
	Q.start("politician", 3, true)
	story.flags["favor_brokered"] = true
	game.notify("catered", {"event": "harvest_supper", "guests": 2})
	check(Q.active("politician") == 3, "a supper for 2 isn't enough")
	game.notify("catered", {"event": "harvest_supper", "guests": 4})
	check(H.unlocked("brokering"), "favor flag + supper for 4: brokering")
	Q.start("politician", 4, true)
	game.notify("bounty_done", {"id": "x"})
	game.notify("bounty_posted", {"id": "crows", "by": "mira"})
	check(Q.progress(Q.chapter("politician", 4)["objectives"][1], Q._prog("politician")[1]) == 0, "bounty_done before posting doesn't count")
	game.notify("bounty_done", {"id": "crows"})
	story.flags["feud_settled"] = true
	Q._check()
	check(H.unlocked("town_board"), "post, finish, settle: town board")
	check(" ".join(PackedStringArray(Q.gate_problems("politician", 5))).contains("approval"), "election needs approval 50")
	load("res://scripts/social.gd").set_approval(62.0)  # social.gd owns approval once merged (fires approval_changed)
	check(Q.available("politician") == 5, "approval 62: Wren offers the election")
	Q.start("politician", 5)
	for who in ["juniper", "mira", "bram", "wren"]:
		game.notify("talked", {"who": who})
	game.notify("election", {"won": false, "votes": 1})
	check(Q.active("politician") == 5, "losing the election doesn't finish it")
	events.clear()
	game.notify("election", {"won": true, "votes": 3})
	check(H.unlocked("mayor") and story.flags.has("mayor"), "winning: mayor")
	check(_had_event("line_done", "line", "politician"), "line_done fires after chapter 5")
	check(String(game.folk["bram"]["log"][0]["text"]).contains("is the mayor"), "everyone remembers the new mayor")
	_reset_ui()


# ---------- story facts and the quest log ----------

func _test_story_and_log() -> void:
	var s: Dictionary = story.state()
	check(int(s.get("quest.politician", -1)) == 5 and int(s.get("quest.cook", -1)) == 4, "story snapshot has quest.<line>")
	check(story.check("quest.delver >= 3", s), "beats can check quest.delver >= 3")
	_reset_ui()
	check(Q._button != null and Q._button.is_inside_tree(), "Quests button on screen")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_J
	ev.pressed = true
	check(H.input(main, ev) and Q.is_log_open(), "J opens the quest log")
	var t: String = main.hud._dlg_text.text
	check(t.contains("Cook") and t.contains("Delver") and t.contains("Smith") and t.contains("Politician"), "the log lists all four lines")
	check(_labels() == ["Cook", "Delver", "Smith", "Politician", "Close"], "tap a line for details")
	_pick_label("Smith")
	t = main.hud._dlg_text.text
	check(t.contains("Ch1 A cold forge: done") and t.contains("Ch3 Water without the can"), "smith details: done and next chapters")
	check(H.input(main, ev) and not main.hud.is_open(), "J closes it")
	_level("combat", 1)
	Q.show_log("smith")
	check(String(main.hud._dlg_text.text).contains("locked") and String(main.hud._dlg_text.text).contains("Combat 6"), "a locked chapter says what opens it")
	main.hud.pick_escape()
	check(not main.hud.is_open(), "Escape closes the log")
	main.folk.talk("bram")
	check(not H.input(main, ev) and main.hud.is_open(), "J doesn't close a villager's talk")
	_reset_ui()


# ---------- debug commands ----------

func _test_debug() -> void:
	var dbg = main.debug
	check(dbg != null, "debug tools present")
	if dbg == null:
		return
	check(dbg.run("quests").contains("cook: 4/5"), "quests lists lines")
	check(dbg.run("quest smith 4").contains("Started smith chapter 4"), "quest smith 4 starts it")
	check(Q.active("smith") == 4 and Q.done_count("smith") == 3, "smith now at chapter 4")
	check(dbg.run("qdone smith").contains("Finished smith chapter 4") and H.unlocked("order_board"), "qdone finishes with the reward")
	check(dbg.run("qdone delver").contains("chapter 4") and H.unlocked("map_selling"), "qdone starts and finishes the next chapter")
	check(dbg.run("quest nope 1").begins_with("Usage"), "bad line: usage")
	check(dbg.run("unlock head_chef").contains("Unlocked head_chef") and H.unlocked("head_chef"), "unlock <id>")
	check(dbg.run("unlock zzz").contains("not a BUILD_PLAN id"), "unknown unlock id warns")
	check(dbg.run("unlocks").contains("[x] head_chef") and dbg.run("unlocks").contains("[ ] delver_done"), "unlocks lists set and unset")
	dbg.run("unlock all")
	var all := true
	for id in Q.all_unlocks():
		all = all and H.unlocked(id)
	check(all, "unlock all")
	check(dbg.run("help").contains("qdone <line>"), "help lists the quest commands")
	Q.st()["queue"].clear()
