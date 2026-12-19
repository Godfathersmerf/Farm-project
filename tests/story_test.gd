## Headless checks of the story director:
##   godot --headless --path . -s tests/story_test.gd
## Uses a scripted fake backend, so no model or server is needed.
extends SceneTree

var fails := 0


class FakeBackend:
	extends LlmBackend
	var reply := ""
	var ok := true
	var last_messages: Array = []
	var last_schema: Dictionary = {}

	func chat(messages: Array, json_schema: Dictionary = {}) -> Dictionary:
		last_messages = messages
		last_schema = json_schema
		return {"ok": ok, "text": reply, "error": "" if ok else "fake failure"}


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _ids(pool: Array) -> Array:
	return pool.map(func(b): return b["id"])


func _run() -> void:
	var game = root.get_node("Game")
	var story = root.get_node("Story")
	game.delete_save()
	game.new_game()
	story.world = load("res://scripts/farm_story_world.gd").new()
	check(story.beats.size() >= 10, "beats load from story/beats.json (%d)" % story.beats.size())

	# --- conditions ---
	var s := {"day": 4, "rain": true, "gold": 50, "quest": "active", "inv.carrot": 2}
	check(story.check("day >= 3", s) and not story.check("day > 4", s), "numeric conditions")
	check(story.check("rain", s) and not story.check("!rain", s), "bool conditions")
	check(story.check("quest == active", s) and story.check("quest != done", s), "text conditions")
	check(story.check("inv.carrot >= 1", s) and not story.check("inv.pumpkin >= 1", s), "missing keys count as 0")
	story.flags["x"] = true
	check(story.check("flag:x", s) and story.check("!flag:y", s), "flag conditions")
	story.reset()

	# --- eligibility ---
	game.day = 1
	var pool: Array = story.eligible_beats()
	check(pool.is_empty(), "nothing eligible on day 1 before meeting Juniper")
	game.day = 3
	game.npc["met"] = true
	game.rain = true
	pool = story.eligible_beats()
	check(_ids(pool).has("umbrella_in_field") and _ids(pool).has("letter_from_home"), "rainy day 3: umbrella and letter eligible")
	check(not _ids(pool).has("flower_festival"), "festival waits for day 8")

	# --- deterministic fallback (no AI) ---
	story.use_ai = false
	var a: Dictionary = story.fallback_pick(pool, 3)
	var b: Dictionary = story.fallback_pick(pool, 3)
	check(a["id"] == b["id"], "fallback is deterministic (%s)" % a["id"])
	story.tendencies = {"kind": 5}
	check(story.fallback_pick(pool, 3)["id"] == "umbrella_in_field", "fallback leans toward the player's tendencies (kind -> umbrella)")
	story.tendencies = {}

	var pick: Dictionary = await story.choose_next()
	check(not pick.is_empty() and pick["source"] == "fallback", "choose_next without AI uses fallback")
	check(String(pick["text"]).contains("Nessa") or String(pick["text"]) != "", "fallback text filled")
	var again: Dictionary = await story.choose_next()
	check(again.is_empty(), "only one beat per day")

	# --- AI picks ---
	var fake := FakeBackend.new()
	root.add_child(fake)
	story.backend = fake
	story.use_ai = true
	story.reset()
	game.day = 3
	fake.reply = JSON.stringify({"beat_id": "umbrella_in_field", "text": "Wind whips a yellow umbrella over your fence. It says JUNIPER on the handle.", "reason": "rainy and she likes kind moments"})
	pick = await story.choose_next()
	check(pick.get("source", "") == "model" and pick["beat"]["id"] == "umbrella_in_field", "AI choice is used")
	check(String(pick["text"]).begins_with("Wind whips"), "AI text is used")
	var sys: String = fake.last_messages[0]["content"]
	var req: String = fake.last_messages[1]["content"]
	check(req.contains("umbrella_in_field") and req.contains("letter_from_home"), "prompt lists eligible beats")
	check(not req.contains("flower_festival"), "prompt hides ineligible beats")
	check((fake.last_schema["properties"]["beat_id"]["enum"] as Array).has("none"), "schema restricts beat_id to eligible ids + none")
	check(sys.contains("Nessa"), "system prompt names the player")

	# resolve a choice: effects, flags, history, tendencies
	var e0: int = game.energy
	var f0: int = game.juniper_memory.friendship
	var out: Dictionary = story.resolve("umbrella_in_field", 0)
	check(out["ok"] and game.energy == e0 - 8 and game.juniper_memory.friendship == f0 + 8, "choice effects applied by the game")
	check(story.flags.has("returned_umbrella"), "choice sets a story flag")
	check(int(story.tendencies.get("kind", 0)) == 1, "choice tags tracked as tendencies")
	check(game.juniper_memory.facts.back()["text"].contains("umbrella"), "choice fact reaches Juniper's memory")
	check(story.story_history()[0].contains("Umbrella") or story.story_history()[0].contains("umbrella"), "choice recorded in story history")
	check(story.eligible_beats().filter(func(x): return x["id"] == "umbrella_in_field").is_empty(), "once-only beat does not repeat")

	# AI picks an ineligible beat -> fallback
	game.day = 4
	fake.reply = JSON.stringify({"beat_id": "flower_festival", "text": "Festival!", "reason": "x"})
	pick = await story.choose_next()
	check(not pick.is_empty() and pick["source"] == "fallback" and pick["beat"]["id"] != "flower_festival", "ineligible AI pick falls back")

	# AI garbage -> fallback; AI failure -> fallback
	game.juniper_memory.friendship = 45  # makes the locket and painting beats eligible
	game.day = 6
	story.streak = 0
	fake.reply = "I think the umbrella one!"
	pick = await story.choose_next()
	check(not pick.is_empty() and pick["source"] == "fallback", "unparseable AI reply falls back")
	game.day = 7
	story.streak = 0
	fake.ok = false
	pick = await story.choose_next()
	check(not pick.is_empty() and pick["source"] == "fallback", "AI error falls back")
	fake.ok = true

	# AI asks for a quiet day; streak forces one
	game.day = 9
	fake.reply = JSON.stringify({"beat_id": "none", "text": "", "reason": "a lot happened"})
	check((await story.choose_next()).is_empty(), "AI may choose a quiet day")
	game.day = 10
	story.streak = story.max_beats_in_a_row
	fake.reply = JSON.stringify({"beat_id": "flower_festival", "text": "Bunting!", "reason": "x"})
	check((await story.choose_next()).is_empty(), "too many beats in a row forces a quiet day")

	# AI text gets cleaned (no BBCode, length capped); empty text uses the hand-written text
	game.day = 11
	fake.reply = JSON.stringify({"beat_id": "flower_festival", "text": "[b]Big[/b] day! " + "So much bunting. ".repeat(60), "reason": "x"})
	pick = await story.choose_next()
	check(pick["beat"]["id"] == "flower_festival" and not String(pick["text"]).contains("[b]") and String(pick["text"]).length() <= 420, "AI text cleaned and capped")

	# choice requirements
	game.inv["pumpkin"] = 0
	var opts: Array = story.choices_for(story.get_beat("flower_festival"))
	check(opts[0]["disabled"] and not opts[2]["disabled"], "choice needing a pumpkin is disabled without one")
	check(not story.resolve("flower_festival", 0)["ok"], "disabled choice can't be resolved")
	game.inv["pumpkin"] = 1
	var g0: int = game.gold
	check(story.resolve("flower_festival", 0)["ok"] and game.gold == g0 + 300 and game.inv["pumpkin"] == 0, "festival prize paid by the game")

	# branching: locket promise -> locket turns up -> tea
	story.reset()
	game.day = 5
	game.juniper_memory.friendship = 30
	story.fired["lost_locket"] = 5
	story.resolve("lost_locket", 1)
	game.day = 6
	check(_ids(story.eligible_beats()).has("locket_turns_up"), "not helping unlocks 'locket turns up'")
	story.resolve("locket_turns_up", 0)
	game.day = 7
	check(_ids(story.eligible_beats()).has("locket_story") and not _ids(story.eligible_beats()).has("locket_turns_up"), "finding it unlocks tea, closes the search")

	# save and load
	game.save_game()
	var saved: Dictionary = story.to_dict()
	game.new_game()
	check(story.flags.is_empty(), "new game resets the story")
	check(game.load_game() and story.flags.has("locket_found") and story.fired.has("lost_locket") and story.log_entries.size() == saved["log"].size(), "story state saves and loads with the game")

	# the real game scene: summary -> beat dialog -> choice
	story.use_ai = false
	story.reset()
	game.new_game()
	game.day = 2
	game.npc["met"] = true
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	story.use_ai = false
	main.play_story_beat()
	await process_frame
	check(main.hud.is_open() and main.hud._dlg_title.text == "A letter from home", "morning beat shows as a dialog (%s)" % main.hud._dlg_title.text)
	var gold0: int = game.gold
	main.hud.pick(0)
	check(game.gold == gold0 + 60 and main.hud._dlg_text.text.contains("60g"), "picking a choice applies it and shows the result")
	main.hud.pick(0)
	check(not main.hud.is_open(), "OK closes it")

	game.delete_save()
	print("FAILED %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)
