## The forest and the Old Mine: maps and ladders, the pickaxe and rocks, loot and shipping,
## monsters (spawning, hitting, bumping, dodging, blacking out), saving.
##   godot --headless --path . -s tests/mine_test.gd
extends SceneTree

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


## Can you walk from a to b, counting rocks as passable (they break)?
func _reachable(A, area: String, a: Vector2i, b: Vector2i) -> bool:
	var seen := {a: true}
	var q := [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == b:
			return true
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if seen.has(n) or "#t".contains(A.ground(area, n)):
				continue
			seen[n] = true
			q.append(n)
	return false


func _rock_with_room(A, main, area: String, want: String) -> Array:
	var s: Vector2i = A.size_of(area)
	for y in range(1, s.y - 1):
		for x in range(1, s.x - 1):
			var c := Vector2i(x, y)
			if A.ground(area, c) != want:
				continue
			var below := c + Vector2i.DOWN
			if main.world.tile(below) == "," and A.exit_at(area, below).is_empty():
				return [c, below]
	return []


func _run() -> void:
	var game = root.get_node("Game")
	var A = load("res://scripts/areas.gd")
	var M = load("res://scripts/mine.gd")
	var WoodR = load("res://scripts/wood.gd")
	game.delete_save()
	game.new_game()
	game.rain = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var p = main.player
	var hud = main.hud
	var mon = main.monsters

	# --- maps and ladders ---
	check(A.exit_at("town", Vector2i(24, 1))[0] == "forest", "the town's forest arch leads to the forest")
	check(A.exit_at("forest", Vector2i(20, 27))[0] == "town", "and the forest leads back to town")
	check(A.exit_at("forest", Vector2i(20, 3))[0] == "cave1", "the cave mouth in the forest leads to floor 1")
	for n in range(1, 6):
		var a := "cave%d" % n
		var up := Vector2i(-1, -1)
		var down := Vector2i(-1, -1)
		for c in A.EXITS[a]:
			if A.ground(a, c) == "U":
				up = c
			elif A.ground(a, c) == "L":
				down = c
		check(up.x >= 0, "%s has a ladder up" % a)
		if n < 5:
			check(down.x >= 0 and A.EXITS[a][down][0] == "cave%d" % (n + 1), "%s has a ladder down to floor %d" % [a, n + 1])
			check(_reachable(A, a, up, down), "%s: you can get from the ladder up to the ladder down" % a)
		else:
			check(down.x < 0, "floor 5 is the bottom")
		var arrive: Vector2i = A.EXITS[a][up][1]
		check(A.exit_at(A.EXITS[a][up][0], arrive).is_empty(), "%s: going up doesn't land you on another exit" % a)

	# --- walking in for real ---
	main.go_to_area("forest", Vector2i(20, 4))
	check(main.world.area == "forest" and mon.list.size() == 3, "the forest has 3 slimes")
	main.go_to_area("cave1", Vector2i(3, 4))
	check(main.world.area == "cave1" and mon.list.size() == 4, "floor 1 has 4 slimes")
	await process_frame
	check(main.night.color.v < 0.85, "it's dim underground")
	check(game.skills["data"].get("exploration", {}).get("seen_areas", []).has("cave1"), "a new cave floor counts as a new place (Exploration XP)")

	# --- the pickaxe and rocks ---
	var pick := -1
	for i in game.SLOTS.size():
		if game.SLOTS[i]["id"] == "pick":
			pick = i
	check(pick == 4, "the pickaxe is tool 5")
	mon.clear()
	var rk: Array = _rock_with_room(A, main, "cave1", "r")
	check(not rk.is_empty(), "floor 1 has a rock to break")
	var rock: Vector2i = rk[0]
	p.place(rk[1], "up")
	game.sel = 0
	var e0: int = game.energy
	main.act()
	check(M.hits("cave1", rock) == 0 and game.energy == e0, "the hoe doesn't break rocks")
	game.sel = pick
	main.act()
	check(M.hits("cave1", rock) == 1 and game.energy == e0 - M.PICK_ENERGY, "a pickaxe swing chips it and costs energy")
	main.act()
	check(M.is_broken("cave1", rock) and main.world.tile(rock) == ",", "two swings break a floor-1 rock")
	check(int(game.inv.get("stone", 0)) >= 1, "it gives stone")
	check(not main.world.is_blocked(rock), "you can walk where the rock was")
	check(main.world.is_solid(Vector2i(0, 0)) and main.world.tile(Vector2i(0, 0)) == "#", "cave walls are solid")

	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ores := {}
	for i in 40:
		for k in M.loot("cave4", "R", rng):
			ores[k] = true
	check(ores.has("copper") and ores.has("iron"), "deep ore rocks give copper and iron")
	check(M.rock_hp("cave1", "r") == 2 and M.rock_hp("cave3", "R") == 4, "deeper rocks are tougher")

	# shipping and pay
	game.inv["copper"] = 2
	var bag: int = M.bag_count()
	check(bag >= 3, "finds are counted in the bag")
	main.go_to_area("farm", Vector2i(8, 3))
	p.place(Vector2i(8, 3), "up")
	game.sel = 0
	main.act()  # the shipping bin is above
	hud.close_dialog()
	check(M.bag_count() == 0 and int(game.bin.get("copper", 0)) == 2, "the shipping bin takes everything from the mine")
	var g0: int = game.gold
	var stone: int = int(game.bin.get("stone", 0))
	game.end_day(false)
	hud.close_dialog()
	check(game.gold >= g0 + 2 * 15 + stone * 2, "ore and stone are paid overnight")
	check(not M.is_broken("cave1", rock), "cave rocks are back the next morning")

	# a rock outside comes back after a few nights, and that survives saving
	var frock := Vector2i(-1, -1)
	for y in 28:
		for x in 40:
			if A.ground("forest", Vector2i(x, y)) == "r":
				frock = Vector2i(x, y)
				break
		if frock.x >= 0:
			break
	game.mine["rocks"][M.key("forest", frock)] = {"broken": M.OUTSIDE_REGROW}
	game.save_game()
	game.new_game()
	game.load_game()
	check(M.is_broken("forest", frock), "a broken forest rock survives save/load")
	game.end_day(false)
	hud.close_dialog()
	check(M.is_broken("forest", frock), "and stays gone for a night or two")

	# chopping in the forest
	var tree := Vector2i(-1, -1)
	for y in range(2, 26):
		for x in range(2, 38):
			if WoodR.choppable("forest", Vector2i(x, y)):
				tree = Vector2i(x, y)
				break
		if tree.x >= 0:
			break
	check(tree.x >= 0, "forest trees can be chopped")

	# --- monsters ---
	main.go_to_area("cave5", Vector2i(3, 4))
	var kinds := {}
	for m in mon.list:
		kinds[m["kind"]] = true
	check(kinds.has("king_slime") and kinds.has("crab") and kinds.has("blue_slime"), "floor 5 has the Slime King, rock crabs and blue slimes")
	check(mon.list.size() == mon.cap(), "a full set spawns")
	mon.clear()
	game.energy = 100
	p.place(Vector2i(3, 5), "down")
	var s = mon.spawn("slime", Vector2i(3, 6))
	var cxp: int = int(game.skills["skills"]["combat"]["xp"]) + int(game.skills["skills"]["combat"]["level"]) * 1000
	check(mon.at_tile(p.facing_tile()) == s, "a slime right in front of you is found")
	game.sel = pick
	var hp0: int = s["hp"]
	main.act()
	check(int(s["hp"]) < hp0, "Use swings at it and does damage")
	var cxp1: int = int(game.skills["skills"]["combat"]["xp"]) + int(game.skills["skills"]["combat"]["level"]) * 1000
	check(cxp1 > cxp, "hitting a monster gives combat XP")
	var ok := false
	for i in 10:
		if not mon.list.has(s):
			ok = true
			break
		s["pos"] = Vector2(3, 6) * 16 + Vector2(8, 12)
		mon.hit(s, 6)
	check(ok, "enough hits beat it")

	# bumping
	var b = mon.spawn("blue_slime", Vector2i(10, 10))
	b["pos"] = p.px + Vector2(8, 13)
	mon._grace = 0.0
	var e1: int = game.energy
	mon.bump(b)
	check(game.energy < e1, "a bump costs energy")
	var e2: int = game.energy
	mon.bump(b)
	check(game.energy == e2, "but not again right away")
	mon._grace = 0.0
	p.roll(Vector2.RIGHT)
	if p.is_rolling():
		mon.bump(b)
		check(game.energy == e2, "a dodge roll avoids the bump")
	for i in 60:
		if not p.is_rolling():
			break
		await process_frame
	mon._grace = 0.0
	game.energy = 3
	game.inv["copper"] = 4
	mon.bump(b)
	await process_frame
	check(main.world.area == "forest" and game.energy == 15, "at 0 energy you black out and wake at the mine entrance")
	check(int(game.inv["copper"]) == 2 and hud.is_open(), "having dropped half your finds")
	hud.close_dialog()

	game.delete_save()
	print("FAILED %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)
