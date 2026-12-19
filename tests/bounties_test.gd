## Bounties (scripts/bounties.gd): the town board, troubles from real state, the cap of 3, progress by events,
## rewards, turning in (board and talk), fetch bounties, named bounties once only, posting with the unlock,
## villagers finishing what you posted, debug commands, save and load.
##   godot --headless --path . -s tests/bounties_test.gd
extends SceneTree

var fails := 0
var events := []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _fired(name: String) -> Array:
	return events.filter(func(e): return e[0] == name)


func _count(mon, kind: String) -> int:
	var n := 0
	for m in mon.list:
		if m["kind"] == kind:
			n += 1
	return n


func _plant(game, n: int) -> void:
	for i in n:
		game.field["%d,6" % (3 + i)] = {"water": false, "crop": "radish", "age": 0}


func _clear_board(B) -> void:
	B.st()["board"].clear()


func _run() -> void:
	var game = root.get_node("Game")
	var story = root.get_node("Story")
	var B = load("res://scripts/bounties.gd")
	var H = load("res://scripts/hooks.gd")
	game.delete_save()
	game.new_game()
	game.rain = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	game.event.connect(func(n, d): events.append([n, d]))
	var hud = main.hud
	var mon = main.monsters

	# --- wiring ---
	check(H.script_of("bounties") != null, "bounties.gd loads as a hooks system")
	check(H.EVENTS.has("bounty_posted") and H.EVENTS.has("bounty_done"), "bounty events are listed in Hooks.EVENTS")
	check(load("res://scripts/areas.gd").KINDS["board"].get("system", "") == "bounties", "the town board routes to bounties")
	check(game.ext.get("bounties", null) == null or B.board().is_empty(), "a new game starts with an empty board")

	# --- the board opens from the town ---
	main.go_to_area("town", Vector2i(33, 11))
	main.player.place(Vector2i(33, 11), "up")
	main.act()
	check(hud.is_open() and hud._dlg_title.text == "Town notice board", "using the notice board opens the bounty board")
	check(hud._dlg_text.text.contains("No bounties") and hud._dlg_text.text.contains("Wren"), "an empty board says so, with Wren's pinned notes")
	hud.close_dialog()

	# --- troubles come from real state ---
	game.day = 2
	B.overnight()
	check(B.board().is_empty(), "nothing wrong, nothing posted (no dice)")
	_plant(game, 3)
	check(not B.problem("crows").is_empty(), "3 seedlings: the crows are real")
	story.flags["scarecrow"] = true
	check(B.problem("crows").is_empty(), "a scarecrow (story flag) keeps the crows away")
	story.flags.erase("scarecrow")
	B.overnight()
	check(B.find("crows").is_empty() and B.st()["since"].has("crows"), "Juniper notices the crows but waits a day (patience)")
	game.day = 3
	B.overnight()
	var crows: Dictionary = B.find("crows")
	check(not crows.is_empty() and crows["who"] == "juniper" and crows["by"] == "juniper", "next night Juniper posts the crow bounty")
	var posted := _fired("bounty_posted")
	check(posted.size() == 1 and posted[0][1]["id"] == "crows" and posted[0][1]["by"] == "juniper", "bounty_posted {id, by} fires")
	check(B.board_text().contains("Crows at the seedlings") and B.board_text().contains("Juniper"), "the board shows who posted it")

	check(B.problem("forest_slimes").is_empty(), "day 3: the forest slimes aren't a problem yet")
	game.day = 4
	check(not B.problem("forest_slimes").is_empty(), "day 4, nobody has cleared the forest: Wren's trouble is real")
	B.st()["forest_clear"] = 3
	check(B.problem("forest_slimes").is_empty(), "clearing forest monsters recently means no trouble")
	B.st()["forest_clear"] = 0
	check(B.problem("wild_floor").is_empty(), "no mine floor gone wild before you've been down")
	B.st()["seen"]["cave2"] = 1
	B.st()["seen"]["cave1"] = 3
	game.day = 8
	check(B.wild_floor() == 2, "floor 2 unvisited for a week has gone wild")
	game.rain = true
	check(not B.problem("fetch_wood").is_empty(), "rain soaks Mira's woodpile")
	game.rain = false

	# --- cap of 3 ---
	game.rain = true
	B.overnight()  # notices forest slimes, wild floor; posts fetch_wood (patience 0) and fetch_coin waits
	game.day = 9
	B.overnight()
	check(B.board().size() == B.CAP and B.CAP == 3, "the board never holds more than 3 (%d)" % B.board().size())
	game.day = 10
	B.overnight()
	check(B.board().size() == 3, "still 3 the next night")
	var wf: Dictionary = B._make("wild_floor")
	check(wf["area"] == "cave2" and String(wf["title"]).contains("2") and String(wf["why"]).contains("floor 2"), "a wild-floor bounty names its floor")
	check(B.post("fetch_coin").is_empty(), "posting past the cap is refused")
	game.rain = false

	# --- crows on the farm, progress by events ---
	main.go_to_area("farm", Vector2i(3, 4))
	await process_frame
	await process_frame
	check(_count(mon, "crow") == 4, "the crows show up on the farm while the bounty is up (%d)" % _count(mon, "crow"))
	check(load("res://art/cave/../bounties/crow.png") != null, "the crow sprite loads")
	game.notify("monster_defeated", {"kind": "slime", "area": "farm", "boss": false})
	game.notify("monster_defeated", {"kind": "crow", "area": "forest", "boss": false})
	check(int(B.find("crows")["have"]) == 0, "the wrong monster or the wrong place doesn't count")
	var c0: Dictionary = mon.list.filter(func(m): return m["kind"] == "crow")[0]
	mon.defeat(c0)  # the real path: monsters.gd fires monster_defeated
	check(int(B.find("crows")["have"]) == 1, "beating a real crow on the farm counts")
	for i in 3:
		game.notify("monster_defeated", {"kind": "crow", "area": "farm", "boss": false})
	check(B.is_ready(B.find("crows")), "4 crows: the bounty is ready")
	game.notify("monster_defeated", {"kind": "crow", "area": "farm", "boss": false})
	check(int(B.find("crows")["have"]) == 4, "progress stops at the goal")

	# --- rewards and turning in at the board ---
	var g0: int = game.gold
	var f0: int = game.memory_of("juniper").friendship
	var xp0: int = int(game.skills["xp"])
	check(B.take("crows") and B.find("crows")["taken"], "you can take a bounty")
	B.show_board(main)
	check(hud.is_open() and hud._dlg_text.text.contains("ready"), "the board marks a finished bounty ready")
	B.show_bounty(main, "crows")
	check(hud._dlg_text.text.contains("Reward") and hud._dlg_text.text.contains("4 of 4"), "a bounty page shows who, why, reward and progress")
	hud.pick(0)  # Turn it in
	check(B.find("crows").is_empty(), "turning it in takes it off the board")
	check(game.gold == g0 + 80, "reward: gold (%d -> %d)" % [g0, game.gold])
	check(game.memory_of("juniper").friendship > f0, "reward: friendship with the poster")
	check(int(game.skills["xp"]) >= xp0 + 15, "reward: Combat XP")
	var done := _fired("bounty_done")
	check(done.size() == 1 and done[0][1]["id"] == "crows" and done[0][1]["by"] == "player", "bounty_done {id} fires")
	check(game.npc["log"][0]["kind"] == "bounty_done", "Juniper remembers you answered her notice")
	check(game.rumors[-1]["news"].contains("notice"), "and it starts a good rumor")
	hud.close_dialog()
	_plant(game, 0)
	B.overnight()
	check(B.find("crows").is_empty(), "the crows don't come straight back (cooldown)")

	# --- turning in by talking to the poster; fetch bounties ---
	_clear_board(B)
	B.post("forest_slimes", "", true)
	for i in 3:
		game.notify("monster_defeated", {"kind": "slime", "area": "forest", "boss": false})
	check(int(B.st()["forest_clear"]) == game.day, "beating forest slimes marks the forest cleared")
	g0 = game.gold
	game.notify("talked", {"who": "mira"})
	check(not B.find("forest_slimes").is_empty(), "talking to someone else doesn't turn it in")
	game.notify("talked", {"who": "wren"})
	check(B.find("forest_slimes").is_empty() and game.gold == g0 + 100, "talking to Wren turns in her finished bounty")

	B.post("fetch_wood", "", true)
	game.inv["wood"] = 2
	check(not B.is_ready(B.find("fetch_wood")) and B.complete("fetch_wood") == "", "a fetch bounty needs the items")
	game.inv["wood"] = 7
	check(B.is_ready(B.find("fetch_wood")), "carrying 5 wood makes it ready")
	g0 = game.gold
	check(B.complete("fetch_wood") != "" and game.inv["wood"] == 2 and game.gold == g0 + 60, "turning in hands over 5 wood and pays")

	# --- named bounties: hint, once only, trophy ---
	_clear_board(B)
	events.clear()
	check(B.named_status("slime_king") == "", "nobody mentions the Slime King at first")
	main.go_to_area("cave3", Vector2i(3, 4))
	check(B.named_status("slime_king") == "posted" and not B.find("slime_king").is_empty(), "reaching floor 3: Bram's hint puts the Slime King on the board")
	check(game.folk["bram"]["log"][0]["kind"] == "bounty_hint", "Bram remembers telling you")
	check(game.rumors[-1]["news"].contains("Slime King"), "and the hint goes round as a rumor")
	var king_g: int = game.gold
	game.notify("monster_defeated", {"kind": "king_slime", "area": "cave5", "boss": true})
	check(B.is_ready(B.find("slime_king")), "beating the Slime King finishes the named bounty")
	B.complete("slime_king")
	check(B.named_status("slime_king") == "done" and game.gold == king_g + 400, "turned in: done, and Bram pays")
	check(B.st()["trophies"].size() == 1 and B.board_text().contains("Trophies"), "a trophy line goes on the board")
	check(game.folk["bram"]["log"][0]["kind"] == "bounty_named", "Bram remembers (Game.remember_for)")
	check(game.rumors[-1]["news_you"].contains("Slime King"), "and starts a good rumor about you")
	king_g = game.gold
	game.notify("monster_defeated", {"kind": "king_slime", "area": "cave5", "boss": true})
	main.go_to_area("cave4", Vector2i(3, 4))
	check(B.find("slime_king").is_empty() and game.gold == king_g and B.st()["trophies"].size() == 1, "named bounties happen once only")
	check(B.debug_command("bounty", ["slime_king"]).contains("already"), "and can't be posted again")

	# the mid-game one: Combat 6 and Wren's rumor, then Old Gloop on the forest path
	game.skills["skills"]["combat"]["level"] = 5
	B.overnight()
	check(B.named_status("old_gloop") == "", "Old Gloop waits for Combat 6")
	game.skills["skills"]["combat"]["level"] = 6
	B.overnight()
	check(B.named_status("old_gloop") == "posted" and B.find("old_gloop")["who"] == "wren", "Combat 6: Wren's rumor and the Old Gloop bounty")
	main.go_to_area("forest", Vector2i(20, 25))
	await process_frame
	await process_frame
	check(_count(mon, "gloop") == 1, "Old Gloop is on the forest path")
	main.go_to_area("town", Vector2i(24, 3))
	main.go_to_area("forest", Vector2i(20, 25))
	await process_frame
	await process_frame
	check(_count(mon, "gloop") == 1, "only one Old Gloop, however often you come back")
	var gl: Dictionary = mon.list.filter(func(m): return m["kind"] == "gloop")[0]
	var bram_n: int = game.folk["bram"]["log"].size()
	mon.defeat(gl)
	check(B.is_ready(B.find("old_gloop")), "beating Old Gloop for real finishes it")
	check(game.folk["bram"]["log"].size() == bram_n, "Old Gloop isn't mistaken for the Slime King (monsters.gd)")
	game.notify("talked", {"who": "wren"})
	check(B.named_status("old_gloop") == "done" and B.st()["trophies"].size() == 2, "told Wren: done, second trophy")
	main.go_to_area("town", Vector2i(24, 3))
	main.go_to_area("forest", Vector2i(20, 25))
	await process_frame
	await process_frame
	check(_count(mon, "gloop") == 0, "Old Gloop stays gone")

	# --- posting needs the unlock (Politician) ---
	_clear_board(B)
	events.clear()
	_plant(game, 3)
	game.day = 20
	B.st()["last"].erase("crows")
	check(B.current_problems().has("crows"), "Juniper has a problem nobody's posted")
	check(not B.can_post() and B.player_post("crows").contains("town board") and B.board().is_empty(), "posting needs the town_board unlock")
	B.show_board(main)
	var labels := []
	for c in hud._choices:
		labels.append(c["label"])
	check(not labels.has("Pin up a bounty"), "no posting button without it")
	H.unlock("town_board")
	check(B.can_post(), "town_board unlocks posting")
	B.show_board(main)
	labels = []
	for c in hud._choices:
		labels.append(c["label"])
	check(labels.has("Pin up a bounty"), "the board offers posting")
	B.show_post(main)
	check(hud._dlg_text.text.contains("crows"), "the posting menu lists villagers' current troubles")
	hud.pick(0)
	var pb: Dictionary = B.find("crows")
	check(not pb.is_empty() and pb["by"] == "player" and pb["who"] == "juniper", "you pinned it up for Juniper")
	posted = _fired("bounty_posted")
	check(posted.size() == 1 and posted[0][1]["by"] == "player" and posted[0][1]["for"] == "juniper", "bounty_posted {id, by: player}")
	hud.close_dialog()
	check(B.player_post("crows").contains("isn't real") or B.find("crows") == pb, "can't post the same trouble twice")
	# a bounty you posted that nobody takes gets done by a villager
	game.day = 22
	B.overnight()
	check(not B.find("crows").is_empty(), "the villagers give you a few days to take it")
	game.day = 23
	B.overnight()
	done = _fired("bounty_done")
	check(B.find("crows").is_empty() and done.size() == 1 and done[0][1]["by"] == "bram", "after 3 days Bram answers it (anyone can)")
	check(game.npc["log"][0]["kind"] == "bounty_done", "Juniper remembers who answered the notice you pinned up")
	# taken ones wait for you
	_clear_board(B)
	B.st()["last"].erase("crows")
	B.player_post("crows")
	B.take("crows")
	game.day = 30
	B.overnight()
	check(not B.find("crows").is_empty(), "a bounty you took waits for you")

	# --- crows go away on their own after the harvest ---
	game.field.clear()
	B.overnight()
	check(B.find("crows").is_empty(), "no seedlings left: the crows move on")

	# --- save and load ---
	_clear_board(B)
	B.post("forest_slimes", "", true)
	game.notify("monster_defeated", {"kind": "slime", "area": "forest", "boss": false})
	B.take("forest_slimes")
	game.save_game()
	game.new_game()
	check(game.ext.get("bounties", {}).is_empty() or B.board().is_empty(), "new game: fresh board")
	game.load_game()
	var lb: Dictionary = B.find("forest_slimes")
	check(not lb.is_empty() and B.progress(lb) == 1 and lb["taken"], "the board, progress and 'taken' survive save and load")
	check(B.named_status("slime_king") == "done" and B.st()["trophies"].size() == 2, "named state and trophies survive save and load")
	check(H.unlocked("town_board"), "unlock survives too")
	for i in 2:
		game.notify("monster_defeated", {"kind": "slime", "area": "forest", "boss": false})
	check(B.is_ready(lb) and B.complete("forest_slimes") != "", "a loaded bounty can still be finished")

	# --- through a real night ---
	_clear_board(B)
	game.day = 40
	game.rain = false
	main.go_to_area("farm", Vector2i(3, 4))
	game.end_day(false)
	hud.close_dialog()
	check(not B.find("wild_floor").is_empty(), "Game.end_day runs the overnight check (floor 2 still wild)")
	for b in B.board():
		check(not B.problem(b["id"]).is_empty(), "%s on the board is a real trouble" % b["id"])

	# --- debug commands ---
	_clear_board(B)
	check(B.debug_command("bounties", []).contains("Board (0/3)"), "debug: bounties")
	check(B.debug_command("bounty", ["wild_floor"]).contains("Posted"), "debug: bounty <id>")
	check(B.debug_command("bdone", ["wild_floor"]).contains("Bounty done"), "debug: bdone <id>")
	check(B.debug_command("named", []).contains("slime_king: done"), "debug: named")
	check(B.debug_command("nope", []) == "", "unknown commands are left to others")
	check(main.debug == null or main.debug.run("bounties").contains("Board"), "the debug console reaches bounties")
	check(B.debug_help().size() == 4, "debug help rows")

	game.delete_save()
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit()
