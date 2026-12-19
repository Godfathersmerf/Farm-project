## Checks that the features work TOGETHER (wood, fishing, seasons, villagers, story), the gaps the
## post-mortem found after merging them:
##   godot --headless --path . -s tests/integration_test.gd
extends SceneTree

var fails := 0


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
	var Fishing = load("res://scripts/fishing.gd")
	var FolkLines = load("res://scripts/folk_lines.gd")
	var N: int = game.DAYS_PER_SEASON
	game.delete_save()
	game.new_game()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var hud = main.hud
	var p = main.player
	var mg = main.fishing_game

	# --- every tool keeps its number key all year ---
	var same := true
	for d in [1, N + 1, 2 * N + 1, 3 * N + 1]:
		game.day = d
		game.inv["strawberry_seed"] = 3  # an out-of-season seed in the bag must not push tools along
		game.rebuild_slots()
		same = same and main._slot_index("hoe") == 0 and main._slot_index("can") == 1 \
			and main._slot_index("axe") == 2 and main._slot_index("rod") == 3
	check(same, "hoe 1, can 2, axe 3, rod 4 in every season")
	check(game.SLOTS.size() < 20, "the hotbar doesn't grow each time it is rebuilt")

	# --- winter: snow is not rain ---
	game.day = 3 * N + 1
	game.rain = true
	game.minute = 9 * 60
	game.rebuild_slots()
	check(game.weather_word() == "snowy", "rain in winter is snow")
	check(main._ctx()["weather"] == "snowy" and main.folk._ctx("bram")["weather"] == "snowy", "the AI is told it's snowing")
	game.npc["met"] = true
	game.npc["talked_day"] = game.day - 1
	check(main.lines.greet().begins_with("Snow day"), "Juniper calls it a snow day")
	game.folk["wren"]["met"] = true
	game.folk["wren"]["talked_day"] = game.day - 1
	check(FolkLines.greet("wren").begins_with("SNOW"), "so does Wren")
	check(story.build_request(story.eligible_beats(), story.state()).contains("snowing"), "the story director is told it's snowing")

	# --- winter: ice fishing ---
	check(Fishing.biting("river", 18 * 60, "winter", false).filter(func(o): return o[0] == "pike").is_empty(), "no rain-only pike in the snow")
	game.sel = main._slot_index("rod")
	p.place(Vector2i(17, 9), "down")  # the frozen farm pond is below
	var e0: int = game.energy
	main.act()
	check(mg.active and game.energy == e0 - Fishing.CAST_ENERGY - Fishing.ICE_EXTRA, "winter fishing chips through the ice (costs more energy)")
	check(Fishing.FISH[mg.fish_id]["seasons"].is_empty() or Fishing.FISH[mg.fish_id]["seasons"].has("winter"), "only winter-proof fish bite")
	mg.cancel()

	# --- fish and wood as gifts ---
	game.fishing["bag"] = {"carp": 1}
	var gifts: Array = game.giftable(load("res://scripts/cast.gd").FOLK["bram"]["gifts"])
	check(gifts.has("carp"), "Bram can be given a fish")
	var f0: int = game.memory_of("bram").friendship
	FolkLines.gift("bram", "carp")
	check(not game.fishing["bag"].has("carp"), "the fish leaves your bag")
	check(game.memory_of("bram").friendship == f0 + 16, "Bram loves fish")
	check(String(game.folk["bram"]["log"][0]["text"]).contains("a pond carp"), "Bram remembers 'a pond carp'")
	game.inv["wood"] = 2
	game.npc["gift_day"] = 0
	main.lines.gift("wood")
	check(game.inv["wood"] == 1 and String(game.npc["log"][0]["text"]).contains("a bundle of firewood"), "Juniper takes wood and remembers 'a bundle of firewood'")

	# --- the story sees chopping and fishing ---
	game.stats["felled"] = 2
	game.fishing["caught"] = {"carp": 2, "chub": 1}
	var snap: Dictionary = story.state()
	check(int(snap.get("felled", -1)) == 2 and int(snap.get("fish_caught", -1)) == 3, "story facts: trees felled and fish caught")
	story.world.apply_effects({"items": {"carp": 1}})
	check(int(game.fishing["bag"].get("carp", 0)) == 1, "a story effect can hand you a fish")

	# --- story events fit the season ---
	game.npc["met"] = true
	game.folk["bram"]["met"] = true
	game.rain = true
	var winter_pool: Array = _ids(story.eligible_beats())
	check(not winter_pool.has("umbrella_in_field") and not winter_pool.has("bram_rowboat"), "no umbrella-in-the-rain or rowboat events in winter")
	game.day = 2 * N + 1  # fall
	check(not _ids(story.eligible_beats()).has("flower_festival"), "no flower festival in fall")
	game.day = N + 1  # summer
	check(_ids(story.eligible_beats()).has("flower_festival"), "the flower festival is a summer event")

	# --- the night summary doesn't count withered crops as ready ---
	game.day = N
	game.field = {"6,6": {"water": true, "crop": "strawberry", "age": 9}}
	var got := {}
	game.day_ended.connect(func(s): got.merge(s, true), CONNECT_ONE_SHOT)
	game.end_day(false)
	hud.close_dialog()
	check(got.get("withered", 0) == 1 and got.get("ready", -1) == 0, "a ripe crop that withers isn't counted as ready")

	game.delete_save()
	print("ALL PASSED" if fails == 0 else "FAILED %d" % fails)
	quit(1 if fails > 0 else 0)
