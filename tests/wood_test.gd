## Headless checks for wood chopping (axe, trees, stumps that regrow, wood to ship or gift):
##   godot --headless --path . -s tests/wood_test.gd
extends SceneTree

var fails := 0

const TREE := Vector2i(23, 2)    # a tree inside the farm, with grass below it
const BELOW := Vector2i(23, 3)
const BIN_SPOT := Vector2i(8, 3)  # just below the shipping bin


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _pick(hud, label: String) -> bool:
	for i in hud.choice_count():
		if String(hud._choices[i]["label"]).begins_with(label):
			hud.pick(i)
			return true
	return false


func _key(main, keycode: int) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.physical_keycode = keycode
	main._unhandled_input(e)


func _night(main, game) -> void:
	game.end_day(false)
	main.hud.close_dialog()


func _run() -> void:
	var game = root.get_node("Game")
	var Wood = load("res://scripts/wood.gd")
	var Cast = load("res://scripts/cast.gd")
	game.delete_save()
	game.new_game()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var hud = main.hud
	var p = main.player
	var world = main.world

	# the axe is in the hotbar, picked with its number key
	var axe: int = main._slot_index("axe")
	check(axe >= 0, "axe is a hotbar slot")
	_key(main, KEY_1 + axe)
	check(game.sel == axe, "its number key (%d) picks the axe" % (axe + 1))
	check(hud._slots.size() == game.SLOTS.size(), "hotbar shows the axe button")

	# which trees can be chopped
	check(Wood.choppable("farm", TREE), "a tree inside the farm can be chopped")
	check(not Wood.choppable("farm", Vector2i(0, 5)) and not Wood.choppable("farm", Vector2i(10, 0)), "the map's edge trees can't")
	check(not Wood.choppable("farm", BELOW), "grass can't")
	check(world.is_actable(TREE), "clicking a tree walks you to it")

	# using another tool on a tree does nothing but give a hint
	game.sel = 0
	p.place(BELOW, "up")
	var e0: int = game.energy
	main.act()
	check(game.energy == e0 and game.inv["wood"] == 0 and Wood.hits("farm", TREE) == 0, "the hoe doesn't chop")

	# three swings fell it
	game.sel = axe
	main.act()
	check(Wood.hits("farm", TREE) == 1 and game.energy == e0 - Wood.ENERGY, "one swing: a notch, costs energy")
	check(world.tile(TREE) == "t", "still a tree after one swing")
	main.act()
	main.act()
	check(game.inv["wood"] == Wood.YIELD, "felled: got %d wood" % Wood.YIELD)
	check(game.energy == e0 - Wood.ENERGY * Wood.SWINGS, "felling costs %d energy" % (Wood.ENERGY * Wood.SWINGS))
	check(Wood.is_stump("farm", TREE) and world.tile(TREE) == "k", "a stump is left")
	check(world.is_blocked(TREE), "the stump blocks walking")
	check(game.stats["felled"] == 1, "felled count")
	check(game.folk["bram"]["log"].size() > 0 and game.folk["bram"]["log"][0]["kind"] == "firsttree", "Bram hears about your first tree")

	# chopping a stump does nothing
	var e1: int = game.energy
	main.act()
	check(game.inv["wood"] == Wood.YIELD and game.energy == e1, "a stump gives no wood and costs no energy")

	# too tired to swing
	game.energy = 2
	main._use_on_tree(Vector2i(24, 2), game.SLOTS[axe])
	check(game.energy == 2 and Wood.hits("farm", Vector2i(24, 2)) == 0, "no swing without energy")
	game.energy = game.max_energy

	# a half-chopped tree heals overnight; save and load keep the stump
	main._use_on_tree(Vector2i(24, 2), game.SLOTS[axe])
	check(Wood.hits("farm", Vector2i(24, 2)) == 1, "half-chopped neighbour")
	_night(main, game)
	check(Wood.hits("farm", Vector2i(24, 2)) == 0, "half-chopped tree heals overnight")
	check(game.trees[Wood.key("farm", TREE)]["stump"] == Wood.REGROW_DAYS - 1, "stump counts down")
	game.save_game()
	game.trees = {}
	game.inv["wood"] = 0
	check(game.load_game(), "save loads")
	check(Wood.is_stump("farm", TREE) and game.inv["wood"] == Wood.YIELD, "stump and wood survive save/load")

	# an older save (no trees, no wood) still loads
	var f := FileAccess.open(game.SAVE_PATH, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	f = null
	d.erase("trees")
	d["inv"].erase("wood")
	d["bin"].erase("wood")
	d["stats"].erase("felled")
	f = FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f = null
	check(game.load_game() and game.trees.is_empty() and game.inv["wood"] == 0 and game.stats["felled"] == 0, "an older save loads with no stumps")
	game.inv["wood"] = Wood.YIELD
	game.trees[Wood.key("farm", TREE)] = {"stump": Wood.REGROW_DAYS - 1}

	# shipping: crops go straight in; wood asks first
	p.place(BIN_SPOT, "up")
	game.inv["radish"] = 2
	main.act()
	check(game.bin["radish"] == 2 and hud.is_open(), "bin takes crops, then asks about the wood")
	check(_pick(hud, "Keep it") and game.inv["wood"] == Wood.YIELD and game.bin["wood"] == 0, "you can keep your wood")
	main.act()
	check(_pick(hud, "Ship all") and game.bin["wood"] == Wood.YIELD and game.inv["wood"] == 0, "or ship it")
	var g0: int = game.gold
	var shipped0: int = game.stats["shipped"]
	var summary := {}
	var grab := func(s): summary.merge(s)
	game.day_ended.connect(grab)
	_night(main, game)
	game.day_ended.disconnect(grab)
	check(game.gold == g0 + 2 * game.CROPS["radish"]["sell"] + Wood.YIELD * game.GOODS["wood"]["sell"], "wood sells for %dg each overnight" % game.GOODS["wood"]["sell"])
	check(game.stats["shipped"] == shipped0 + 2, "\"crops shipped\" counts only crops")
	check(", ".join(summary.get("sold", [])).contains("%d wood" % Wood.YIELD), "the day summary lists the wood")

	# no wood: the bin works as before (no question)
	main.act()
	check(not hud.is_open(), "bin with no wood doesn't ask")

	# the stump grows back
	for i in Wood.REGROW_DAYS:
		_night(main, game)
	check(not Wood.is_stump("farm", TREE) and world.tile(TREE) == "t", "the tree grows back after %d nights" % Wood.REGROW_DAYS)
	check(game.trees.is_empty(), "nothing left to track")

	# wood is a gift: Bram (a boatwright) loves it
	game.inv["wood"] = 3
	main.folk.talking = "bram"
	main.folk._menu("bram", "Hmph.")
	check(_pick(hud, "Give a gift"), "gift menu offered with wood in the bag")
	var before: int = game.folk_memory["bram"].friendship
	check(_pick(hud, "Wood"), "wood is in the gift menu")
	check(game.folk_memory["bram"].friendship == before + 16, "Bram loves wood: +16")
	check(game.inv["wood"] == 2, "the gift takes one wood")
	check(String(game.folk["bram"]["log"][0]["text"]).contains("bundle of firewood"), "Bram remembers the firewood")
	main.folk.talking = ""
	hud.close_dialog()
	for id in ["mira", "wren"]:
		check(Cast.FOLK[id]["gifts"].has("wood"), "%s has a wood reaction" % id)

	game.delete_save()
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
