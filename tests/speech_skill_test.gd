## Headless checks for the Speech tree (perk data, XP hooks, every perk's effect):
##   godot --headless --path . -s tests/speech_skill_test.gd
extends SceneTree

var fails := 0
var Skills
var SpeechSkill


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


## Take a perk, earning Speech XP first if the framework wants points or levels.
func _take(id: String) -> bool:
	for i in 200:
		if Skills.learn(id):
			return true
		Skills.add_xp("speech", 50, "test")
	return false


func _talk_to(main, id: String) -> void:
	var w = main.folk.walkers[id]
	main.player.place(w.tile + Vector2i.LEFT, "right")
	main.world.blockers = {}
	main.act()


func _labels(hud) -> PackedStringArray:
	var out: PackedStringArray = []
	for i in hud.choice_count():
		out.append(String(hud._choices[i]["label"]))
	return out


func _pick(hud, label: String) -> bool:
	for i in hud.choice_count():
		if String(hud._choices[i]["label"]).begins_with(label):
			hud.pick(i)
			return true
	return false


func _speech_xp() -> int:
	return int(root.get_node("Game").skills["xp"])


func _run() -> void:
	Skills = load("res://scripts/skills.gd")
	SpeechSkill = load("res://scripts/skills/speech.gd")
	var game = root.get_node("Game")
	var Gossip = load("res://scripts/gossip.gd")
	var JuniperLines = load("res://scripts/juniper_lines.gd")
	game.delete_save()
	game.new_game()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var hud = main.hud
	game.rain = false

	# --- data ---
	var cells := {}
	var ok_data := true
	for id in SpeechSkill.PERKS:
		var p: Dictionary = SpeechSkill.PERKS[id]
		ok_data = ok_data and id.begins_with("speech_") and int(p["row"]) in range(4) and int(p["col"]) in range(3)
		var cell := "%d,%d" % [p["row"], p["col"]]
		ok_data = ok_data and not cells.has(cell)
		cells[cell] = true
		for r in p.get("requires", []):
			ok_data = ok_data and SpeechSkill.PERKS.has(r) and int(SpeechSkill.PERKS[r]["row"]) < int(p["row"])
		for s in p["effects"]:
			ok_data = ok_data and String(s).begins_with("speech_")
	check(ok_data, "perk data: speech_ ids and stats, unique grid cells, requires sit above")

	# --- no perks: game behaves as before ---
	check(SpeechSkill.price(100) == 100 and SpeechSkill.sell_bonus(500) == 0 and SpeechSkill.quest_gold(150) == 150, "no perks, no price changes")
	check(SpeechSkill.ai_ctx("mira").is_empty(), "no perks, no AI notes")

	# --- XP hooks through real play ---
	var xp0 := _xp_total(game)
	game.inv["carrot"] = 3
	_talk_to(main, "mira")
	check(_xp_total(game) - xp0 == SpeechSkill.XP["talk"], "first hello gives speech XP")
	var f0: int = game.memory_of("mira").friendship
	_pick(hud, "Chat")
	await process_frame
	check(_xp_total(game) - xp0 == SpeechSkill.XP["talk"] + SpeechSkill.XP["chat"], "chat gives speech XP")
	for i in 6:
		_pick(hud, "Chat")
		await process_frame
	check(_xp_total(game) - xp0 == SpeechSkill.XP["talk"] + SpeechSkill.XP["chat"] * SpeechSkill.CHAT_CAP, "chat XP is capped per day")
	var before := _xp_total(game)
	_pick(hud, "Give a gift")
	check(not _labels(hud)[0].contains("loves"), "no Gift Sense: no hint in the gift menu")
	_pick(hud, "Carrot")
	await process_frame
	check(_xp_total(game) - before == SpeechSkill.XP["gift_loved"], "loved gift gives the big gift XP")
	check(game.memory_of("mira").friendship - f0 == 16, "loved gift friendship unchanged without perks")
	check(not _labels(hud).has("Give a gift"), "one gift a day without Generous Heart")
	_pick(hud, "Goodbye")

	# --- perks ---
	check(_take("speech_warm_greeting") and _take("speech_warm_greeting"), "take Warm Greeting rank 2")
	game.day += 1
	var b0: int = game.memory_of("bram").friendship
	_talk_to(main, "bram")
	check(game.memory_of("bram").friendship - b0 == 8, "Warm Greeting 2: hello gives 4 + 4")
	_pick(hud, "Goodbye")

	check(_take("speech_gift_sense"), "take Gift Sense")
	_talk_to(main, "mira")
	_pick(hud, "Give a gift")
	var ls := _labels(hud)
	check(ls.size() > 0 and ls[0].contains("loves"), "Gift Sense marks Mira's loved carrot: " + (ls[0] if ls.size() > 0 else ""))
	_pick(hud, "Never mind")
	_pick(hud, "Goodbye")

	check(_take("speech_haggler"), "take Haggler")
	check(SpeechSkill.price(100) == 90, "Haggler 1: 10% off")
	game.gold = 1000
	game.buy_seeds("radish", 5)
	check(game.gold == 1000 - int(round(75 * 0.9)), "seed purchase uses the haggled price")
	_take("speech_haggler")
	check(SpeechSkill.price(100) == 80, "Haggler 2: 20% off")

	check(_take("speech_thoughtful"), "take Thoughtful Giver")
	game.day += 1
	game.inv["carrot"] = 3
	f0 = game.memory_of("mira").friendship
	_talk_to(main, "mira")
	var hello: int = game.memory_of("mira").friendship - f0
	_pick(hud, "Give a gift")
	_pick(hud, "Carrot")
	check(game.memory_of("mira").friendship - f0 - hello == 20, "Thoughtful 1: loved carrot 16 -> 20")
	_pick(hud, "Goodbye")

	check(_take("speech_confidant"), "take Confidant")
	check(SpeechSkill.chat_tier(0) == 1 and SpeechSkill.chat_tier(3) == 3, "Confidant: small talk one heart warmer")
	var ctx: Dictionary = SpeechSkill.ai_ctx("mira")
	check(int(ctx.get("secret_bonus", 0)) == 20 and String(ctx.get("player_notes", "")).contains("trust"), "Confidant: AI context notes")
	var brain = main.folk.brains["mira"]
	var prompt: String = brain.build_system_prompt(main.folk._ctx("mira"))
	check(prompt.contains("HOW YOU FEEL ABOUT"), "AI prompt carries the speech note")
	var p = brain.profile
	if p.secret != "":
		brain.memory.friendship = p.secret_friendship - 10
		check(brain.build_system_prompt(main.folk._ctx("mira")).contains("A SECRET YOU MAY NOW SHARE"), "Confidant: secret 20 friendship sooner")
	check(_take("speech_market_charm"), "take Market Charm")
	check(SpeechSkill.sell_bonus(1000) == 50, "Market Charm 1: +5% shipping")
	game.bin["radish"] = 10
	var g0: int = game.gold
	game.end_day(false)
	check(game.gold - g0 == 400 + 20, "end of day pays the Market Charm bonus (400 + 20)")
	hud.close_dialog()

	check(_take("speech_good_word"), "take Good Word")
	var w0: int = game.memory_of("wren").friendship
	var rid: int = Gossip.start("bram", "Nessa caught a fish", "you caught a fish")
	var r: Dictionary = {}
	for x in game.rumors:
		if int(x["id"]) == rid:
			r = x
	Gossip._learn("wren", r, "bram")
	check(game.memory_of("wren").friendship - w0 == 2, "Good Word: hearing about you gives +2")
	w0 = game.memory_of("wren").friendship
	rid = Gossip.start("bram", "the river is high")
	for x in game.rumors:
		if int(x["id"]) == rid:
			r = x
	Gossip._learn("wren", r, "bram")
	check(game.memory_of("wren").friendship == w0, "Good Word: other news gives nothing")

	check(_take("speech_generous"), "take Generous Heart")
	game.day += 1
	game.inv["carrot"] = 5
	_talk_to(main, "mira")
	_pick(hud, "Give a gift")
	_pick(hud, "Carrot")
	check(_labels(hud).has("Give a gift"), "Generous Heart: a second gift is offered")
	_pick(hud, "Give a gift")
	_pick(hud, "Carrot")
	check(not _labels(hud).has("Give a gift"), "Generous Heart: no third gift")
	_pick(hud, "Goodbye")

	check(_take("speech_deal_maker"), "take Deal Maker")
	game.npc["quest"] = "active"
	game.inv["carrot"] = 3
	g0 = game.gold
	main._on_quest_done()
	await process_frame
	check(game.gold - g0 == 225, "Deal Maker: Juniper's favor pays 225")
	check(String(game.npc["log"][0]["text"]).contains("225"), "Juniper remembers the real amount")

	check(_take("speech_beloved"), "take Beloved")
	var before_f := {}
	for id in ["juniper", "mira", "bram", "wren"]:
		before_f[id] = game.memory_of(id).friendship
	game.end_day(false)
	var all_up := true
	for id in before_f:
		all_up = all_up and (game.memory_of(id).friendship == mini(100, before_f[id] + 1) or game.memory_of(id).friendship > before_f[id])
	check(all_up, "Beloved: everyone +1 each morning")
	check(String(SpeechSkill.ai_ctx("bram").get("player_notes", "")).contains("charming"), "Beloved: AI note")

	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(fails)


func _xp_total(_game) -> int:
	return _speech_xp()
