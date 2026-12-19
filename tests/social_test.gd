## Headless checks for the social system (scripts/social.gd): rumor tone, slow approval, backfire,
## blunting, the social web, brokering, the election (majority, not unanimity), save/load, debug, G key.
##   godot --headless --path . -s tests/social_test.gd
extends SceneTree

var fails := 0
var game
var S
var events := []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _got(name: String) -> Array:
	return events.filter(func(e): return e[0] == name)


## The crop a villager likes most (by friendship), so the mini talker gives its best gift.
func _best(gifts: Dictionary) -> String:
	var best := ""
	for k in gifts:
		if game.CROPS.has(k) and (best == "" or int(gifts[k]["friend"]) > int(gifts[best]["friend"])):
			best = k
	return best


## A dedicated talker's day: hello and the best gift for everyone (like tests/sim.gd's talker).
func _talker_day(jl) -> void:
	var SS = load("res://scripts/skills/speech.gd")
	game.minute = 9 * 60
	for id in ["juniper"] + game.folk.keys():
		var n: Dictionary = game.state_of(id)
		if n["talked_day"] != game.day:
			n["talked_day"] = game.day
			game.befriend_id(id, SS.talk_friend(4))
		var gifts: Dictionary = jl.GIFTS if id == "juniper" else load("res://scripts/cast.gd").FOLK[id]["gifts"]
		var item := _best(gifts)
		game.inv[item] = int(game.inv.get(item, 0)) + 1
		if SS.can_gift(n):
			if id == "juniper":
				jl.gift(item)
			else:
				load("res://scripts/folk_lines.gd").gift(id, item)
	game.notify("harvested", {"crop": "radish"})


func _reset() -> void:
	game.delete_save()
	game.new_game()
	game.rain = false
	game.endless = true


func _run() -> void:
	game = root.get_node("Game")
	var H = load("res://scripts/hooks.gd")
	var Gossip = load("res://scripts/gossip.gd")
	var Cast = load("res://scripts/cast.gd")
	_reset()
	S = H.script_of("social")
	check(S != null, "social.gd loads through Hooks")
	game.event.connect(func(n, d): events.append([n, d]))

	# ---------- rumor tone ----------
	var g1: int = Gossip.start("mira", "Nessa gave Mira a carrot, and Mira loved it", "you gave Mira a carrot")
	var g2: int = Gossip.start("bram", "Bram found Nessa asleep in the field at 2 AM and carried them home", "Bram had to carry you home from the field at 2 AM")
	var g3: int = Gossip.start("bram", "Bram caught a catfish as long as a fence post")
	var g4: int = Gossip.start("mira", "Nessa gave Mira a kale, and Mira said a polite thanks", "you gave Mira a kale")
	check(S.tone_of(g1) == "good" and S.about_of(g1) == "player", "a gift rumor is good news about the player")
	check(S.tone_of(g2) == "bad" and S.about_of(g2) == "player", "passing out is bad news about the player")
	check(S.tone_of(g3) == "neutral" and S.about_of(g3) == "bram", "a town happening is neutral, about its villager")
	check(S.tone_of(g4) == "neutral", "a polite-thanks gift is neutral")
	check(S.set_tone(g3, "good") and S.tone_of(g3) == "good", "set_tone changes a tone")
	check(not S.set_tone(g3, "spicy") and not S.set_tone(9999, "good"), "set_tone rejects bad input")
	check(game.rumors[0].keys().size() == 6, "Game.rumors keep their shape")
	game.rumors[1]["heard"]["wren"] = "bram"
	check(S.impression("wren") < 0.0, "hearing bad news lowers a villager's impression")
	check(S.impression("mira") > 0.0, "hearing good news raises it")

	# ---------- blunting ----------
	check(S.bad_carried("wren").size() == 1, "Wren carries the bad rumor")
	check(S.blunt("wren", g2), "blunt it by talking to Wren")
	check(S.impression("wren") == 0.0, "Wren no longer holds it against you")
	check(not S.blunt("wren", g2), "can't blunt twice")
	game.rumors[1]["heard"]["juniper"] = "wren"
	check(S.impression("juniper") == 0.0, "Juniper heard the softened version from Wren")
	game.rumors[1]["heard"]["mira"] = "bram"
	check(S.impression("mira") < 0.5, "Mira heard it from Bram, unsoftened")

	# ---------- deeds, spin, rumor_started ----------
	_reset()
	events.clear()
	game.notify("harvested", {"crop": "radish"})
	game.notify("harvested", {"crop": "carrot"})
	game.notify("fish_caught", {"fish": "carp", "level": 1})
	var deeds: Array = S.recent_deeds()
	check(deeds.size() == 2, "harvests and fish are deeds you could spin (%d)" % deeds.size())
	var hd: Array = deeds.filter(func(d): return d["kind"] == "harvest")
	check(hd.size() == 1 and hd[0]["n"] == 2 and String(hd[0]["news"]).contains("2 crops"), "two harvests count as one deed")
	var rid: int = S.spin("mira", hd[0]["key"])
	check(rid > 0 and game.rumors[-1]["source"] == "mira", "spin starts a rumor with Mira")
	check(S.tone_of(rid) == "good", "a spun deed is good news")
	check(_got("rumor_started").size() == 1 and _got("rumor_started")[0][1]["id"] == rid and _got("rumor_started")[0][1]["tone"] == "good", "rumor_started {id, tone} fires")
	check(S.spin("bram", hd[0]["key"]) == -1, "a deed is spun only once")
	check(S.recent_deeds().size() == 1, "...and leaves the list")

	# ---------- backfire: the same rumor to everyone in one day ----------
	S.set_approval(40)
	var others: Array = Cast.everyone().filter(func(v): return v != "mira")
	var r1: Dictionary = S.tell(others[0], rid)
	var r2: Dictionary = S.tell(others[1], rid)
	check(r1["ok"] and r1["backfire"] == "" and r2["backfire"] == "", "telling a couple of people is fine")
	check(S.approval() == 40, "...approval unchanged")
	check(S.would_push(rid), "the menu can warn before the last tell")
	var bad_before: int = game.rumors.size()
	var r3: Dictionary = S.tell(others[2], rid)
	check(r3["backfire"] == "push", "telling everyone the same day backfires")
	check(S.approval() == 40 - S.BACKFIRE_HIT, "backfire costs approval (%d)" % S.approval())
	check(game.rumors.size() == bad_before + 1 and S.tone_of(int(game.rumors[-1]["id"])) == "bad", "...and the town talks about it (bad rumor)")
	check(not S.tell(others[2], rid)["ok"], "can't tell someone who already knows")

	# ---------- backfire: gossip about a friend ----------
	_reset()
	S.set_approval(40)
	var h1: int = Gossip.start("bram", "Bram is fixing up his old rowboat")
	var h2: int = Gossip.start("wren", "Wren saw a fox by the pond at sunrise")
	game.memory_of("bram").friendship = 70
	game.memory_of("wren").friendship = 10
	check(S.about_friend(h1) and not S.about_friend(h2), "Bram is a friend, Wren not yet")
	var fm: int = game.memory_of("mira").friendship
	var t2: Dictionary = S.tell("mira", h2)
	check(t2["backfire"] == "" and S.approval() == 40 and game.memory_of("mira").friendship == fm + 1, "passing on news about a non-friend is fine (+1 with the listener)")
	var t1: Dictionary = S.tell("mira", h1)
	check(t1["backfire"] == "friend" and S.approval() == 40 - S.BACKFIRE_HIT, "gossiping about a friend backfires")
	check(game.memory_of("bram").friendship == 60, "...and the friend is hurt (-10)")

	# ---------- social web and brokering ----------
	_reset()
	events.clear()
	check(S.wants_known().is_empty(), "no wants known at first")
	check(S.WANTS.size() == Cast.everyone().size(), "every villager has a want")
	check(S.matches("bram", "juniper") and S.matches("juniper", "bram"), "Bram can fix Juniper's awning")
	check(not S.matches("bram", "mira"), "Bram and Mira don't match")
	check(S.close_to("juniper").has("mira"), "Juniper and Mira are close (mornings at the stall)")
	check(not S.broker("bram", "juniper"), "can't broker without the unlock")
	H.unlock("brokering")
	check(not S.broker("bram", "juniper"), "can't broker without knowing the want")
	check(S.learn_want("juniper") and S.wants_known() == ["juniper"], "learn_want")
	check(not S.learn_want("juniper"), "learning twice does nothing")
	check(S.broker_options("bram") == ["juniper"], "Bram's broker options: Juniper")
	var fb: int = game.memory_of("bram").friendship
	var fj: int = game.memory_of("juniper").friendship
	S.set_approval(30)
	check(S.broker("bram", "juniper"), "broker Bram and Juniper")
	check(game.memory_of("bram").friendship == fb + S.BROKER_FRIEND and game.memory_of("juniper").friendship == fj + S.BROKER_FRIEND, "both like you more")
	check(S.approval() == 30 + S.BROKER_APPROVAL, "approval up")
	check(_got("favor_brokered").size() == 1 and _got("favor_brokered")[0][1]["a"] == "bram" and _got("favor_brokered")[0][1]["b"] == "juniper", "favor_brokered {a, b} fires")
	check(not S.broker("juniper", "bram"), "a pair is brokered once")
	check(not S.broker("bram", "mira"), "a non-matching pair can't be brokered")
	check(S.close_to("bram").has("juniper"), "brokered pairs show as close")
	check(S.target_parts()[3] == S.BROKER_W, "a brokered favor adds to the approval target")

	# ---------- slow approval: a dedicated talker over a year ----------
	_reset()
	events.clear()
	var jl = load("res://scripts/juniper_lines.gd").new()
	var curve := {}
	var friend_max_day := 0
	var fifty_day := 0
	for d in range(1, 29):
		_talker_day(jl)
		game.end_day(false)
		curve[game.day] = S.approval()
		if friend_max_day == 0 and S.avg_friendship() >= 0.95:
			friend_max_day = game.day
		if fifty_day == 0 and S.approval() >= 50:
			fifty_day = game.day
	print("      approval by morning: ", curve)
	print("      friendship maxed on day %d; approval 50 on day %d" % [friend_max_day, fifty_day])
	check(friend_max_day > 0 and friend_max_day <= 10, "the talker maxes friendship early (day %d)" % friend_max_day)
	check(int(curve.get(friend_max_day, 100)) < 40, "approval lags well behind friendship (%d then)" % int(curve.get(friend_max_day, 100)))
	check(int(curve[8]) < 40, "approval after a season is still under 40 (%d)" % int(curve[8]))
	check(fifty_day >= 10 and fifty_day <= 16, "approval reaches 50 in the second season (day %d)" % fifty_day)
	check(int(curve[29]) >= 68 and int(curve[29]) <= 88, "about 75 by the end of the year (%d)" % int(curve[29]))
	check(_got("approval_changed").size() > 10 and int(_got("approval_changed")[-1][1]["value"]) == S.approval(), "approval_changed {value} fires as it moves")
	var peak: int = S.approval()
	for v in Cast.everyone():
		game.memory_of(v).friendship = 0
	game.end_day(false)
	check(S.approval() < peak, "approval falls when the town cools on you")

	# ---------- election: majority, not unanimity ----------
	_reset()
	events.clear()
	var all: Array = Cast.everyone()
	for i in all.size():
		game.memory_of(all[i]).friendship = 80 if i < all.size() - 1 else 5
	check(not S.vote_of(all[-1]), "%s won't vote for you" % all[-1])
	var gold0: int = game.gold
	var res: Dictionary = S.run_election()
	check(res["won"] and res["yes"] == all.size() - 1 and res["of"] == all.size(), "a majority wins without everyone (%d of %d)" % [res["yes"], res["of"]])
	check(H.unlocked("mayor") and S.is_mayor(), "winning unlocks mayor")
	check(_got("election").size() == 1 and _got("election")[0][1]["won"] == true, "election {won, votes} fires")
	check(game.folk_memory["mira"].facts[-1]["text"].contains("mayor"), "villagers remember you're mayor")
	check(S.run_election().is_empty(), "a mayor doesn't run again")

	_reset()
	for i in all.size():
		game.memory_of(all[i]).friendship = 80 if i < all.size() / 2 else 5
	var fr := {}
	for v in all:
		fr[v] = game.memory_of(v).friendship
	gold0 = game.gold
	res = S.run_election()
	check(not res["won"] and res["yes"] == all.size() / 2, "half the votes is not a majority")
	check(not H.unlocked("mayor") and not S.is_mayor(), "losing doesn't unlock mayor")
	var same: bool = game.gold == gold0
	for v in all:
		same = same and game.memory_of(v).friendship == fr[v]
	check(same, "losing has no penalty")
	check(int(S.st()["next_year"]) == 2 and not S.can_run() and S.run_election().is_empty(), "next try is next year")
	game.day = 29
	check(S.can_run(), "you can run again in year 2")
	game.day = 1
	# bad news can swing a friendly vote
	_reset()
	game.memory_of("mira").friendship = 60
	check(S.vote_of("mira"), "Mira votes yes on friendship alone")
	var b: int = Gossip.start("bram", "Bram found Nessa asleep in the field at 2 AM and carried them home", "Bram had to carry you home")
	S.rumor(b)["heard"]["mira"] = "bram"
	S.tone_of(b)
	check(not S.vote_of("mira"), "...but not after hearing bad news")
	# scheduled election runs overnight at the season's end
	_reset()
	for v in all:
		game.memory_of(v).friendship = 90
	var eday: int = S.call_election()
	check(eday == 7, "an election called on day 1 is held at the end of the season (day %d)" % eday)
	for d in range(7):
		game.end_day(false)
	check(S.is_mayor() and int(S.st()["election_day"]) == 0, "the scheduled election ran overnight")
	check(S.pop_news().size() == 2, "...and its result is queued for the HUD")

	# ---------- save / load ----------
	_reset()
	H.unlock("brokering")
	var sv: int = Gossip.start("mira", "Bram is fixing up his old rowboat")
	S.set_tone(sv, "bad", "bram")
	S.learn_want("mira")
	S.learn_want("juniper")
	S.broker("juniper", "mira")
	S.set_approval(37)
	game.notify("tree_felled", {"area": "farm"})
	game.save_game()
	game.new_game()
	check(game.ext.get("social", {}).is_empty() and S.approval() == 0, "new game clears social state")
	game.load_game()
	check(S.approval() == 37, "approval saves and loads")
	check(S.tone_of(sv) == "bad" and S.about_of(sv) == "bram", "tones save and load")
	check(S.wants_known().has("mira") and S.wants_known().has("juniper"), "known wants save and load")
	check(S.brokered("mira", "juniper"), "brokered pairs save and load")
	check(S.recent_deeds().size() == 1, "recent deeds save and load")
	game.end_day(false)
	check(S.approval() >= 0, "overnight works on loaded (JSON) state")

	# ---------- debug commands ----------
	_reset()
	check(S.debug_command("approval", PackedStringArray(["42"])).begins_with("Approval 42"), "debug: approval n")
	var tr: int = Gossip.start("wren", "Wren saw a fox by the pond at sunrise")
	check(S.debug_command("rumors", PackedStringArray()).contains("fox"), "debug: rumors")
	check(S.debug_command("tone", PackedStringArray([str(tr), "bad"])).contains("bad") and S.tone_of(tr) == "bad", "debug: tone")
	check(S.debug_command("broker", PackedStringArray(["bram", "juniper"])).begins_with("Needs"), "debug: broker needs the unlock")
	check(S.debug_command("politician", PackedStringArray(["3"])).contains("brokering") and H.unlocked("social_web"), "debug: politician n")
	check(S.debug_command("learnwant", PackedStringArray(["juniper"])).contains("Juniper"), "debug: learnwant")
	check(S.debug_command("wants", PackedStringArray()).contains("(known)"), "debug: wants")
	check(S.debug_command("broker", PackedStringArray(["bram", "juniper"])).begins_with("Brokered"), "debug: broker")
	check(S.debug_command("election", PackedStringArray()).contains("votes"), "debug: election")
	check(S.debug_command("nope", PackedStringArray()) == "", "unknown commands fall through")
	check(S.debug_help().size() == 8, "debug help rows")

	# ---------- in game: approval label and the G key ----------
	_reset()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var hud = main.hud
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_G
	check(not H.input(main, key), "G does nothing before a Politician unlock")
	H.unlock("rumor_view")
	H.unlock("social_web")
	var ov: Node = null
	for c in main.get_children():
		if c is CanvasLayer and c.get_child_count() == 1 and c.get_child(0) is Label:
			ov = c
	check(ov != null, "the approval label is attached")
	await create_timer(0.6).timeout
	check(ov != null and ov.get_child(0).visible and String(ov.get_child(0).text).begins_with("Approval"), "approval shows once unlocked")
	main.player.place(Vector2i(3, 12), "down")
	check(H.input(main, key) and hud.is_open() and hud._dlg_title.text == "Willowbrook talk", "G away from villagers opens the town view")
	check(hud._dlg_text.text.contains("Approval"), "the town view shows approval")
	hud.pick(1)
	check(hud._dlg_text.text.contains("wants"), "Town web page")
	hud.pick_escape()
	check(not hud.is_open(), "closes")
	game.notify("harvested", {"crop": "radish"})
	var w = main.folk.walkers["mira"]
	main.player.place(w.tile + Vector2i.LEFT, "right")
	main.world.blockers = {}
	main.act()
	check(hud.is_open() and hud._dlg_title.text == "Mira", "talking to Mira")
	check(H.input(main, key) and hud._dlg_title.text == "Mira", "G inside her talk opens a word with Mira")
	var labels := []
	for ch in hud._choices:
		labels.append(ch["label"])
	check(labels.has("Tell some news") and labels.has("Ask what they need"), "word menu: %s" % str(labels))
	hud.pick(labels.find("Tell some news"))
	check(String(hud._choices[0]["label"]).begins_with("Spin"), "tell menu offers to spin the harvest")
	var n0: int = game.rumors.size()
	hud.pick(0)
	check(game.rumors.size() == n0 + 1 and game.rumors[-1]["source"] == "mira", "spinning from the menu starts a rumor")
	hud.pick_escape()
	check(not hud.is_open() and main.folk.talking == "", "Done closes the talk")

	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit()
