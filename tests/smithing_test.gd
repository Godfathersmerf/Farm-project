## Smithing: the forge (cold until unlocked), smelting, tool and weapon upgrades and their effects,
## sprinklers (craft, place, water overnight), villager orders, events, debug commands, saving.
##   godot --headless --path . -s tests/smithing_test.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


## Pick the dialog choice whose label starts with `prefix`. False if there's none.
func _pick_label(hud, prefix: String) -> bool:
	for i in hud._choices.size():
		if String(hud._choices[i]["label"]).begins_with(prefix):
			hud.pick(i)
			return true
	return false


## Swings of the axe to fell a fresh farm tree.
func _swings_to_fell(game, W, area: String, c: Vector2i) -> int:
	game.trees.erase(W.key(area, c))
	game.energy = 100
	for i in 10:
		var r: Dictionary = W.chop(area, c)
		if r["felled"]:
			game.trees.erase(W.key(area, c))
			return i + 1
	return -1


## Pickaxe hits to break a cave rock.
func _hits_to_break(game, M, area: String, c: Vector2i) -> int:
	game.mine["rocks"].erase(M.key(area, c))
	game.energy = 100
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 10:
		var r: Dictionary = M.swing(area, c, rng)
		if r["broke"]:
			game.mine["rocks"].erase(M.key(area, c))
			return i + 1
	return -1


func _run() -> void:
	var game = root.get_node("Game")
	var S = load("res://scripts/smithing.gd")
	var H = load("res://scripts/hooks.gd")
	var A = load("res://scripts/areas.gd")
	var W = load("res://scripts/wood.gd")
	var M = load("res://scripts/mine.gd")
	var C = load("res://scripts/combat.gd")
	game.delete_save()
	game.new_game()
	game.rain = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var hud = main.hud
	var p = main.player
	var got := []
	game.event.connect(func(n, d): got.append([n, d]))

	# --- contracts ---
	for id in ["copper_bar", "iron_bar", "sprinkler"]:
		check(game.GOODS.has(id) and game.inv.has(id), "%s is in Game.GOODS and the bag" % id)
	for ev in ["smelted", "upgraded", "crafted", "order_done"]:
		check(H.EVENTS.has(ev), "%s is in Hooks.EVENTS" % ev)
	check(H.script_of("smithing") != null, "hooks.gd finds smithing.gd")

	# --- the forge in town: cold until unlocked ---
	var forge_at := Vector2i(-1, -1)
	for o in A.OBJECTS["town"]:
		if o[0] == "forge":
			forge_at = Vector2i(o[1], o[2])
	check(forge_at.x >= 0, "the forge stands in the town square")
	check(A.object_at("town", forge_at).get("system", "") == "smithing", "the forge routes its use to smithing")
	main.go_to_area("town", forge_at + Vector2i(1, 2), "up")
	for i in 60:
		await process_frame
		if main.world.area == "town" and not main._switching:
			break
	check(not main.world.is_blocked(forge_at + Vector2i(1, -1)) and not main.world.is_blocked(forge_at + Vector2i(1, 2)),
		"the tiles above and below the forge stay walkable")
	p.place(forge_at + Vector2i(1, 2), "up")
	main.act()
	check(hud.is_open() and hud._dlg_title.text == "The old forge", "using the cold forge shows the old forge")
	hud.close_dialog()
	check(S.why_not_smelt("copper_bar") != "", "you can't smelt at a cold forge")
	check(S.tool_level("weapon") == 0 and is_equal_approx(S.weapon_mult(), 1.0), "the weapon starts plain")
	var frame_sp = null
	for i in A.OBJECTS["town"].size():
		if A.OBJECTS["town"][i][0] == "forge" and i < main.world._props.size():
			frame_sp = main.world._props[i]
	await process_frame
	check(frame_sp != null and frame_sp.frame == 0, "the forge sprite shows a cold hearth")

	# --- lighting the forge: the first weapon upgrade ---
	got.clear()
	C.reset()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var d0: int = C.roll_damage(100.0, rng)["damage"]
	H.unlock("forge")
	check(S.forge_lit() and S.tool_level("weapon") == 1, "lighting the forge gives the first weapon upgrade")
	check(got.any(func(e): return e[0] == "upgraded" and e[1]["tool"] == "weapon" and int(e[1]["level"]) == 1), "upgraded {tool, level} fires")
	C.reset()
	rng.seed = 11
	var d1: int = C.roll_damage(100.0, rng)["damage"]
	check(d1 == int(round(d0 * 1.25)), "the copper weapon hits 25%% harder (%d -> %d)" % [d0, d1])
	await process_frame
	await process_frame
	check(frame_sp != null and frame_sp.frame >= 1, "the forge sprite shows the fire once lit")
	main.act()
	check(hud.is_open() and hud._dlg_title.text == "The forge", "the lit forge opens its menu")
	hud.close_dialog()
	check(S.why_not_smelt("copper_bar") != "", "lit, but smelting isn't known yet")

	# --- smelting uses ore and wood ---
	H.unlock("smelting")
	game.inv["copper"] = 5
	game.inv["wood"] = 2
	got.clear()
	var made: int = S.smelt("copper_bar", 3)
	check(made == 2 and int(game.inv["copper_bar"]) == 2, "smelting makes bars until the fuel runs out (%d)" % made)
	check(int(game.inv["copper"]) == 1 and int(game.inv["wood"]) == 0, "each bar uses 2 ore and 1 wood")
	check(got.any(func(e): return e[0] == "smelted" and e[1]["bar"] == "copper_bar" and int(e[1]["n"]) == 2), "smelted {bar, n} fires")
	check(S.smelt("iron_bar", 1) == 0, "no iron ore, no iron bar")
	# through the forge menu: choice 0 smelts one copper bar
	game.inv["copper"] = 2
	game.inv["wood"] = 1
	main.act()
	hud.pick(0)
	check(int(game.inv["copper_bar"]) == 3 and hud.is_open(), "the forge menu smelts a bar and stays open")
	hud.close_dialog()

	# --- upgrades change their effects ---
	var tree := Vector2i(-1, -1)
	for y in range(1, A.size_of("farm").y - 1):
		for x in range(1, A.size_of("farm").x - 1):
			if tree.x < 0 and W.choppable("farm", Vector2i(x, y)):
				tree = Vector2i(x, y)
	var rock := Vector2i(-1, -1)
	for y in A.size_of("cave1").y:
		for x in A.size_of("cave1").x:
			if rock.x < 0 and A.ground("cave1", Vector2i(x, y)) == "r":
				rock = Vector2i(x, y)
	var sw0 := _swings_to_fell(game, W, "farm", tree)
	var hit0 := _hits_to_break(game, M, "cave1", rock)
	game.gold = 1000
	game.inv["copper_bar"] = 3
	check(S.why_not_upgrade("axe") == "", "an axe upgrade is ready with 3 copper bars and gold")
	check(S.why_not_upgrade("hoe") != "", "the hoe waits for the sprinklers unlock")
	got.clear()
	main.act()
	_pick_label(hud, "Upgrade gear")
	check(hud._dlg_title.text == "Upgrade gear", "the forge menu opens the upgrade list")
	hud.pick(0)  # axe is first
	hud.close_dialog()
	check(S.tool_level("axe") == 1 and int(game.inv["copper_bar"]) == 0 and int(game.gold) == 850, "upgrading the axe takes the bars and gold")
	check(got.any(func(e): return e[0] == "upgraded" and e[1]["tool"] == "axe"), "upgrading fires upgraded")
	var sw1 := _swings_to_fell(game, W, "farm", tree)
	check(sw0 == 3 and sw1 == 2, "the copper axe fells a tree in one fewer swing (%d -> %d)" % [sw0, sw1])
	S.set_level("pick", 1)
	var hit1 := _hits_to_break(game, M, "cave1", rock)
	check(hit1 == hit0 - 1, "the copper pickaxe breaks a rock in one fewer hit (%d -> %d)" % [hit0, hit1])
	game.inv["iron_bar"] = 3
	check(S.upgrade("axe") and S.tool_level("axe") == 2 and S.tool_name("axe") == "Iron axe", "the axe goes up to iron")
	check(_swings_to_fell(game, W, "farm", tree) == 1, "the iron axe fells a tree in one swing")
	check(not S.upgrade("axe") and S.upgrade_cost("axe").is_empty(), "iron is as far as it goes")

	# hoe energy and can capacity
	H.unlock("sprinklers")
	main.go_to_area("farm", Vector2i(5, 5), "down")
	for i in 60:
		await process_frame
		if main.world.area == "farm" and not main._switching:
			break
	game.sel = 0
	game.energy = 100
	game.field.erase("4,6")
	p.place(Vector2i(4, 5), "down")
	main.act()
	var cost0: int = 100 - int(game.energy)
	S.set_level("hoe", 1)
	game.energy = 100
	game.field.erase("5,6")
	p.place(Vector2i(5, 5), "down")
	main.act()
	var cost1: int = 100 - int(game.energy)
	check(game.field.has("4,6") and game.field.has("5,6") and cost1 == cost0 - 1, "the copper hoe tills for one less energy (%d -> %d)" % [cost0, cost1])
	check(int(game.max_water) == 20, "the can holds 20 to start")
	S.set_level("can", 1)
	check(int(game.max_water) == 30 and S.water_bonus() == 10, "the copper can holds 30")
	S.set_level("can", 2)
	check(int(game.max_water) == 40, "the iron can holds 40")
	check(game.buy_big_can() and int(game.max_water) == 60, "the big can still adds on top of the upgrade (%d)" % game.max_water)

	# --- sprinklers ---
	game.inv["copper_bar"] = 1
	game.inv["iron_bar"] = 1
	got.clear()
	check(S.craft_sprinkler() and int(game.inv["sprinkler"]) == 1 and int(game.inv["copper_bar"]) == 0, "a sprinkler takes a copper and an iron bar")
	check(got.any(func(e): return e[0] == "crafted" and e[1]["item"] == "sprinkler"), "crafted {item} fires")
	check(not S.craft_sprinkler(), "no bars, no sprinkler")
	var spot := Vector2i(6, 8)
	game.field.erase(S.tile_key(spot))
	game.sel = 1  # watering can: on bare soil the use key offers to place the sprinkler
	p.place(spot + Vector2i(0, -1), "down")
	main._unhandled_input(_key(KEY_E))
	check(hud.is_open() and hud._dlg_title.text == "Sprinkler", "using bare field soil with a sprinkler in the bag offers to place it")
	hud.pick(0)
	check(S.has_sprinkler(spot) and int(game.inv["sprinkler"]) == 0, "the sprinkler is placed on the field")
	game.sel = 0
	main._unhandled_input(_key(KEY_E))
	check(hud.is_open() and not game.field.has(S.tile_key(spot)), "using a sprinkler opens its menu instead of tilling under it")
	hud.close_dialog()
	# till around it and one far tile, plant one, then sleep
	for d in S.AROUND:
		game.field[S.tile_key(spot + d)] = {"water": false, "crop": "", "age": 0}
	game.field["3,6"] = {"water": false, "crop": "", "age": 0}
	game.field[S.tile_key(spot + Vector2i(1, 0))]["crop"] = "radish"
	check(game.day == 1, "still day 1 (no random rain tonight)")
	game.end_day(false)
	var all_wet := true
	for d in S.AROUND:
		all_wet = all_wet and bool(game.field[S.tile_key(spot + d)]["water"])
	check(all_wet, "overnight the sprinkler waters all 8 tiles around it")
	check(not game.field["3,6"]["water"], "tiles out of reach stay dry")
	check(int(game.field[S.tile_key(spot + Vector2i(1, 0))]["age"]) == 0, "the crop didn't grow on the night it was dry")
	game.end_day(false)
	check(int(game.field[S.tile_key(spot + Vector2i(1, 0))]["age"]) == 1, "the morning's sprinkler water grows the crop the next night")

	# --- orders ---
	got.clear()
	check(S.open_orders().is_empty(), "no orders before the order board")
	H.unlock("order_board")
	check(S.open_orders().size() == 1, "the order board posts its first order")
	var o: Dictionary = S.open_orders()[0]
	var info: Dictionary = S.order_info(o)
	check(info["who"] == "bram" and info["item"] == "iron_bar" and int(o["due"]) == game.day + 3, "Bram wants iron fittings in 3 days")
	check(game.state_of("bram")["log"].any(func(e): return e["kind"] == "smith_order"), "Bram remembers asking")
	check(S.fill_order(0) == "", "you can't fill it without the bars")
	game.inv["iron_bar"] = 2
	var gold0: int = game.gold
	var f0: int = game.memory_of("bram").friendship
	var msg: String = S.fill_order(0)
	check(msg != "" and int(game.gold) == gold0 + 240 and int(game.inv["iron_bar"]) == 0, "filling Bram's order pays 240g for 2 iron bars")
	check(game.memory_of("bram").friendship > f0, "and Bram likes you more")
	check(got.any(func(e): return e[0] == "order_done" and e[1]["who"] == "bram"), "order_done {who} fires")
	check(S.open_orders().is_empty(), "the filled order comes off the board")
	# a new order each morning, up to 2; late orders drop off
	game.end_day(false)
	check(S.open_orders().size() == 1 and S.order_info(S.open_orders()[0])["who"] == "mira", "overnight Mira posts the next order")
	game.end_day(false)
	check(S.open_orders().size() == 2, "the board holds two orders")
	var due_mira: int = int(S.open_orders()[0]["due"])
	while game.day <= due_mira:
		game.end_day(false)
	check(not S.open_orders().any(func(x): return S.order_info(x)["who"] == "mira" and int(x["i"]) == 1), "Mira's order drops off after its due day")
	check(game.state_of("mira")["log"].any(func(e): return e["kind"] == "smith_order_missed"), "Mira remembers making do")
	check(S.open_orders().size() <= S.MAX_OPEN, "never more than %d open orders" % S.MAX_OPEN)
	# regulars pay more
	S.st()["orders"] = [{"i": 4, "due": game.day + 3}]  # Bram's second order
	check(S.order_pay(S.open_orders()[0]) == int(round(190 * 1.1)), "Bram, a regular, pays 10%% more")
	# through the forge menu
	game.inv["copper_bar"] = 3
	main.go_to_area("town", forge_at + Vector2i(1, 2), "up")
	for i in 60:
		await process_frame
		if main.world.area == "town" and not main._switching:
			break
	p.place(forge_at + Vector2i(1, 2), "up")
	gold0 = game.gold
	hud.close_dialog()  # the night's summary
	main.act()
	check(_pick_label(hud, "Order board"), "the forge menu has the order board")
	hud.pick(0)
	hud.close_dialog()
	check(int(game.gold) == gold0 + 209 and S.open_orders().is_empty(), "the order board fills an order (%d)" % (int(game.gold) - gold0))

	# --- debug commands ---
	var out: Array = _dbg(["toollevels", PackedStringArray()])
	check(out.size() == 1 and String(out[0]).contains("Iron axe"), "debug toollevels lists the tools")
	out = _dbg(["smelt", PackedStringArray(["iron", "2"])])
	check(String(out[0]).contains("2 iron bars"), "debug smelt makes bars (%s)" % out[0])
	out = _dbg(["sprinkler", PackedStringArray()])
	check(int(game.inv["sprinkler"]) == 1, "debug sprinkler gives one")
	out = _dbg(["orders", PackedStringArray(["post"])])
	check(S.open_orders().size() == 1 and String(out[0]).contains("due day"), "debug orders post adds an order")
	out = _dbg(["upgrade", PackedStringArray(["pick"])])
	check(S.tool_level("pick") == 2, "debug upgrade raises a tool")
	check(H.call_all("debug_command", ["nope", PackedStringArray()]).all(func(r): return String(r) == ""), "unknown commands pass through")

	# --- save and load ---
	var water_max: int = game.max_water
	var n_orders: int = S.open_orders().size()
	game.save_game()
	game.new_game()
	check(S.tool_level("axe") == 0 and S.sprinklers().is_empty() and int(game.max_water) == 20, "a new game starts with plain tools")
	game.load_game()
	check(S.tool_level("axe") == 2 and S.tool_level("pick") == 2 and S.tool_level("weapon") == 1, "tool levels load")
	check(S.has_sprinkler(spot), "placed sprinklers load")
	check(S.open_orders().size() == n_orders and int(S.st()["filled"].get("bram", 0)) == 2, "orders and regulars load")
	check(int(game.max_water) == water_max and S.water_bonus() == 20, "the can bonus loads once, not twice (%d)" % game.max_water)
	check(int(game.inv["sprinkler"]) == 1 and int(game.inv["iron_bar"]) >= 2, "bars and sprinklers load in the bag")
	S.apply_water()
	check(int(game.max_water) == water_max, "applying the can bonus again changes nothing")

	game.delete_save()
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit()


## Debug command results from every system, minus the ones that aren't theirs (""), like debug_tools does.
func _dbg(a: Array) -> Array:
	return load("res://scripts/hooks.gd").call_all("debug_command", a).filter(func(r): return String(r) != "")
