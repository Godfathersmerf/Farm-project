## Headless checks for the extra villagers and gossip:
##   godot --headless --path . -s tests/villagers_test.gd
## With the fake model server running (python3 tests/fake_llm_server.py 18080 &),
## it also checks that a cast villager's AI line shows up.
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _talk_to(main, id: String) -> void:
	var w = main.folk.walkers[id]
	var spot: Vector2i = w.tile + Vector2i.LEFT
	main.player.place(spot, "right")
	main.world.blockers = {}
	main.act()


func _pick(hud, label: String) -> bool:
	for i in hud.choice_count():
		if String(hud._choices[i]["label"]).begins_with(label):
			hud.pick(i)
			return true
	return false


func _sim(main, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		main.folk._process(0.1)
		for id in main.folk.walkers:
			main.folk.walkers[id]._process(0.1)
		t += 0.1


func _run() -> void:
	var game = root.get_node("Game")
	var Cast = load("res://scripts/cast.gd")
	var Gossip = load("res://scripts/gossip.gd")
	var FolkLines = load("res://scripts/folk_lines.gd")
	game.delete_save()
	game.new_game()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var hud = main.hud
	var folk = main.folk

	check(folk.walkers.size() == 3, "three extra villagers spawn")
	for id in folk.walkers:
		check(folk.brains[id].profile.display_name == Cast.display_name(id), "%s has an AI profile" % id)
		var spot: String = Cast.spot_at(id, game.minute)
		check(folk._in_spot(folk.walkers[id].tile, spot), "%s starts at their morning spot (%s)" % [id, spot])

	# meet Mira (morning, by the stall)
	_talk_to(main, "mira")
	check(hud.is_open() and hud._dlg_title.text == "Mira", "talking to Mira opens her dialog")
	check(hud._dlg_text.text.contains("bakery"), "Mira's intro line")
	check(game.folk["mira"]["met"] and game.folk_memory["mira"].friendship == 4, "meeting Mira: met, +4 friendship")
	_pick(hud, "Chat")
	check(hud._dlg_text.text.length() > 10, "Mira chats")
	_pick(hud, "Goodbye")
	check(not hud.is_open() and folk.talking == "", "goodbye closes")

	# gift Bram a radish (he loves them) -> a rumor starts with him
	game.inv["radish"] = 2
	_talk_to(main, "bram")
	check(hud._dlg_title.text == "Bram", "talking to Bram")
	check(_pick(hud, "Give a gift"), "gift menu offered")
	_pick(hud, "Radish")
	check(game.folk_memory["bram"].friendship == 4 + 16, "Bram loves radish: +16")
	check(game.rumors.size() == 1 and game.rumors[0]["source"] == "bram", "gift starts a rumor from Bram")
	check(game.folk_memory["bram"].facts[-1]["text"].contains("radish"), "Bram's AI memory has the gift fact")
	_pick(hud, "Goodbye")

	# that evening Bram and Mira are both at the pond, so Mira hears it
	check(Cast.spot_at("bram", 18 * 60) == Cast.spot_at("mira", 18 * 60), "Bram and Mira share the pond in the evening")
	check(Cast.spot_at("bram", 7 * 60) != Cast.spot_at("juniper", 7 * 60), "Bram and Juniper don't meet in the morning")
	game.end_day(false)
	hud.close_dialog()
	var r: Dictionary = game.rumors[0]
	check(r["heard"].has("mira"), "Mira heard about the radish (from %s; Wren meets Bram at the pond at noon, then Mira in the town square)" % r["heard"].get("mira"))
	var mira_facts := ""
	for f in game.folk_memory["mira"].facts:
		mira_facts += f["text"] + "\n"
	check(mira_facts.contains("told you") and mira_facts.contains("radish"), "the gossip is a fact in Mira's memory")
	main.folk.brains["mira"].memory = game.folk_memory["mira"]
	check(main.folk.brains["mira"].build_system_prompt({}).contains("told you: Nessa gave Bram a radish"), "Mira's AI prompt includes the gossip")
	check(not r["heard"].has("juniper"), "Juniper hasn't heard yet")

	# day 2: Bram's catfish happening; Mira greets with the radish news
	check(game.day == 2, "day 2")
	var catfish: Array = game.rumors.filter(func(x): return x["news"].contains("catfish"))
	check(catfish.size() == 1 and catfish[0]["source"] == "bram", "Bram's catfish happening started")
	game.minute = 7 * 60
	folk.reset_positions()
	_talk_to(main, "mira")
	check(hud._dlg_text.text.contains("told me you gave Bram a radish"), "Mira brings up the gossip: " + hud._dlg_text.text)
	_pick(hud, "Goodbye")
	_talk_to(main, "mira")
	check(not hud._dlg_text.text.contains("radish"), "...only once")
	_pick(hud, "Goodbye")

	# morning at the stall: Mira passes the news on to Juniper (and Wren arrives at 9)
	Gossip.spread_now(7 * 60)
	check(r["heard"].has("juniper") and r["heard"]["juniper"] == "mira", "Juniper heard it from Mira")
	game.npc["met"] = true
	var jl: String = main.lines.greet()
	check(jl.contains("Mira mentioned you gave Bram a radish"), "Juniper brings it up: " + jl)

	# Bram tells his own news
	game.minute = 8 * 60
	folk.reset_positions()
	_talk_to(main, "bram")
	var bl: String = hud._dlg_text.text
	_pick(hud, "Goodbye")
	_talk_to(main, "bram")
	var bl2: String = hud._dlg_text.text
	check(bl.contains("catfish") or bl2.contains("catfish"), "Bram tells his catfish story")
	_pick(hud, "Goodbye")

	# schedules: at 1 PM Bram walks from the pond to the farmyard
	game.minute = 13 * 60
	main.player.place(Vector2i(3, 4))
	_sim(main, 40.0)
	check(folk._in_spot(folk.walkers["bram"].tile, "yard"), "Bram walked to the farmyard at 1 PM (at %s)" % folk.walkers["bram"].tile)
	check(folk._in_spot(folk.walkers["wren"].tile, "pond"), "Wren walked to the pond at noon (at %s)" % folk.walkers["wren"].tile)
	for id in folk.walkers:
		check(main.world.tile_in(folk.areas[id], folk.walkers[id].tile) != "f", "%s stays off the field" % id)
	check(main.world.is_blocked(folk.walkers["bram"].tile), "villagers block the player")

	# memory panel cycles through everyone
	hud.toggle_memory()
	check(hud.mem_who == "juniper" and hud._mem_panel.visible, "M shows Juniper")
	hud.toggle_memory()
	check(hud.mem_who == "mira" and hud._mem_text.text.contains("told you"), "M again shows Mira, with gossip")
	hud.toggle_memory()
	hud.toggle_memory()
	hud.toggle_memory()
	check(not hud._mem_panel.visible, "M after Wren closes")

	# save / load keeps villagers and gossip
	game.save_game()
	var fr: int = game.folk_memory["bram"].friendship
	var nr: int = game.rumors.size()
	game.new_game()
	check(game.load_game(), "loads")
	check(game.folk_memory["bram"].friendship == fr and game.rumors.size() == nr and game.folk["mira"]["met"], "villagers and gossip survive save/load")
	check(game.rumors[0]["heard"].has("juniper") and game.told.get("mira", []).size() > 0, "who heard what survives too")

	# old save without villagers still loads
	var d = JSON.parse_string(FileAccess.get_file_as_string(game.SAVE_PATH))
	for k in ["folk", "folk_memory", "rumors", "rumor_seq", "told"]:
		d.erase(k)
	var f := FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	check(game.load_game() and not game.folk["mira"]["met"] and game.rumors.is_empty(), "an older save loads with fresh villagers")

	# a two-week run with gifts every day never breaks and gossip keeps flowing
	game.new_game()
	for day in 13:
		game.inv["carrot"] = 1
		FolkLines.gift(Cast.ids()[day % 3], "carrot")
		game.end_day(false)
		hud.close_dialog()
	var everyone_heard := true
	for id in Cast.everyone():
		var heard := false
		for x in game.rumors:
			if x["heard"].has(id) and x["source"] != id:
				heard = true
		everyone_heard = everyone_heard and heard
	check(everyone_heard, "over two weeks every villager hears some gossip")

	# AI: a cast villager's line comes from the model (only if the fake server is up)
	main.backend.base_url = "http://127.0.0.1:18080"
	main.ai_ok = await main.backend.check_health()
	if main.ai_ok:
		game.minute = 8 * 60
		folk.reset_positions()
		game.folk["wren"]["met"] = true
		_talk_to(main, "wren")
		for i in 100:
			await process_frame
			if hud._dlg_text.text.contains("I remember"):
				break
		check(hud._dlg_text.text.contains("I remember") and hud._dlg_title.text == "Wren", "Wren's greeting comes from the model")
		main._on_player_said("Any news?")
		for i in 100:
			await process_frame
			if not folk.brains["wren"].busy:
				break
		check(hud._dlg_text.text.contains("I remember"), "typing to Wren goes to her AI")
		main.backend.base_url = "http://127.0.0.1:1"
		_pick(hud, "Chat")
		for i in 200:
			await process_frame
			if not hud._thinking.visible:
				break
		check(not hud._dlg_text.text.contains("I remember") and hud._dlg_text.text != "", "Wren falls back to scripted lines when the server dies")
	else:
		print("SKIP  AI checks (fake server not running)")

	game.delete_save()
	print("FAILED %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)
