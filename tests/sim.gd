## Headless pacing simulator: fast-forwards whole days with a scripted auto-player so you can see
## gold, skill XP and levels and perk points over a run without playing it.
##
##   godot --headless --path . -s tests/sim.gd -- [days] [strategy] [seed] [perks=on|off]
##   godot --headless --path . -s tests/sim.gd -- days=28 strategy=all seed=7 perks=off
##
## Strategies: farmer, explorer, fighter, talker, mixed, or all (runs the five in turn).
## Prints one line per day and a summary; writes the per-day table to /tmp/sim_<strategy>.csv.
##
## It drives the real rules (Game, FarmingSkill, Wood, Fishing, Mine, Combat, CombatSkill, FolkLines,
## JuniperLines, Skills), so XP hooks and perk effects fire as in play. What it can't play, it
## approximates (see APPROXIMATIONS below and the notes in each strategy).
##
## APPROXIMATIONS
## - Time: actions advance Game.minute by estimates (field action 2 min, axe/pick swing 2 min,
##   cast + minigame 15 min, walking 160 tiles per game hour as in BALANCE.md). Dialogs pause the
##   clock in the game, so talking itself is free; walking to villagers is not. Bed by 1 AM.
## - Fishing minigame: skipped. A hook lands with a fixed chance by fish level (CATCH below,
##   +0.10 with Patient Angler), then the same calls main._on_fish_done makes (add_catch, on_catch).
## - Monsters (monsters.gd needs the scene, sprites and real-time movement): each fight swings
##   Combat.roll_damage at the foe's hp, calling CombatSkill.on_hit / on_defeat and rolling its drop
##   like Monsters.hit / defeat. Getting bumped is a chance per fight (BUMP below); a bump is dodged
##   (on_dodge) or costs energy through CombatSkill.on_hurt like Monsters.bump. Respawns: one foe
##   per game hour on the floor, up to the floor's cap.
## - Villagers are assumed to be findable every day (most stand on the farm in the morning).
## - Story director beats are not played (their gold/items/friendship are not counted).
## - Rain uses the run's seeded RNG; Keen Eye's tree seed drop (wood.gd) uses its own random
##   generator, so runs with that perk can differ slightly from run to run.
extends SceneTree

const STRATEGIES := ["farmer", "explorer", "fighter", "talker", "mixed"]
const SKILL_IDS := ["farming", "exploration", "combat", "speech"]
const SHORT := {"farming": "farm", "exploration": "expl", "combat": "comb", "speech": "spch"}
const MILESTONES := [3, 6, 10]
## Per-day action counters, printed at the end of each day line and written to the CSV.
const ACTS := ["harvest", "casts", "fish", "trees", "rocks", "fights", "ko", "gifts", "dummy"]
const BED := 25 * 60            # be home and asleep by 1 AM (pass-out is 2 AM)
const TILES_PER_HOUR := 160.0   # BALANCE.md 1b
const T_FIELD := 2              # game minutes per till / plant / water / harvest
const T_SWING := 2              # per axe or pickaxe swing
const T_CAST := 15              # cast, wait for the bite, reel
const T_REFILL := 10            # walk to the pond and back
## Tiles between areas, along the one road: farm - town - forest - cave1 - ... - cave5.
const ROUTE := ["farm", "town", "forest", "cave1", "cave2", "cave3", "cave4", "cave5"]
const LEG := {"farm": 40, "town": 30, "forest": 25, "cave1": 35, "cave2": 35, "cave3": 35, "cave4": 35}
## Chance a hooked fish is landed in the minigame, by fish level (BALANCE.md: commons ~3 in 4).
const CATCH := {1: 0.85, 2: 0.65, 3: 0.45}
## Chance per fight that the foe bumps you once (the king bumps 3 times a fight), and that a bump is rolled through.
const BUMP := {"slime": 0.5, "blue_slime": 0.6, "bat": 0.7, "crab": 0.6, "king_slime": 1.0}
const DODGE := 0.3
## Which trees a strategy may spend SP in (tree points are spent in their own tree whatever the strategy).
## What a strategy keeps back from the bin for gifts: [each giftable crop, fish, wood].
const KEEP := {"talker": [4, 4, 0], "mixed": [2, 2, 2]}
const FOCUS := {"farmer": ["farming", "speech"], "explorer": ["exploration"], "fighter": ["combat", "exploration"],
	"talker": ["speech", "farming"], "mixed": ["farming", "speech", "exploration", "combat"]}

var G  # the Game autoload
var SK
var FS
var ES
var SS
var CS
var WoodS
var FishS
var MineS
var CombatS
var MonS
var AreasS
var CastS
var FolkL
var JunL

var opts := {"days": 28, "strategy": "farmer", "seed": 1, "perks": true}
var rng := RandomNumberGenerator.new()
var jl  # JuniperLines instance (its greet/chat/gift are instance methods)
var area := "farm"
var strat := ""
var field_tiles: Array = []   # farm "f" tiles, row by row
var trees: Dictionary = {}    # area -> choppable tree tiles
var rocks: Dictionary = {}    # area -> [ore rocks..., plain rocks...]
var today := {}               # per-day counters
var reached := {}             # skill -> {level: day}
var perk_log: Array = []
var rows: Array = []
var events := {}              # first day of: pumpkin seeds unlocked, Juniper's favor done


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var t0 := Time.get_ticks_msec()
	_parse_args()
	G = root.get_node("Game")
	G.paused = true
	# Loaded here, not as member defaults: these scripts name the Game autoload, which isn't
	# registered yet when a -s script's members are initialised.
	SK = load("res://scripts/skills.gd")
	FS = load("res://scripts/skills/farming.gd")
	ES = load("res://scripts/skills/exploration.gd")
	SS = load("res://scripts/skills/speech.gd")
	CS = load("res://scripts/skills/combat.gd")
	WoodS = load("res://scripts/wood.gd")
	FishS = load("res://scripts/fishing.gd")
	MineS = load("res://scripts/mine.gd")
	CombatS = load("res://scripts/combat.gd")
	MonS = load("res://scripts/monsters.gd")
	AreasS = load("res://scripts/areas.gd")
	CastS = load("res://scripts/cast.gd")
	FolkL = load("res://scripts/folk_lines.gd")
	JunL = load("res://scripts/juniper_lines.gd")
	var save_path: String = G.SAVE_PATH
	var had_save := FileAccess.file_exists(save_path)
	var backup := FileAccess.get_file_as_bytes(save_path) if had_save else PackedByteArray()
	_index_world()
	var list: Array = STRATEGIES if opts["strategy"] == "all" else [opts["strategy"]]
	var summaries: Array = []
	for s in list:
		if not STRATEGIES.has(s):
			print("Unknown strategy '%s'. Use one of %s or all." % [s, ", ".join(STRATEGIES)])
			continue
		summaries.append(_run(s))
	if summaries.size() > 1:
		print("\n==== ALL STRATEGIES (%d days, seed %d, perks %s) ====" % [opts["days"], opts["seed"], "on" if opts["perks"] else "off"])
		for line in summaries:
			print(line)
	# end_day() saves every morning: put the player's own save back (or remove the sim's).
	if had_save:
		var f := FileAccess.open(save_path, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	else:
		G.delete_save()
	print("\nsim took %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(0)


func _parse_args() -> void:
	var pos := 0
	for a in OS.get_cmdline_user_args():
		var k := ""
		var v: String = a
		if a.contains("="):
			k = a.get_slice("=", 0)
			v = a.get_slice("=", 1)
		else:
			k = ["days", "strategy", "seed"][mini(pos, 2)]
			pos += 1
		match k:
			"days":
				opts["days"] = maxi(1, int(v))
			"strategy":
				opts["strategy"] = v
			"seed":
				opts["seed"] = int(v)
			"perks":
				opts["perks"] = v != "off" and v != "0" and v != "false"


func _index_world() -> void:
	for y in AreasS.size_of("farm").y:
		for x in AreasS.size_of("farm").x:
			if AreasS.ground("farm", Vector2i(x, y)) == "f":
				field_tiles.append(Vector2i(x, y))
	for a in ROUTE:
		var s: Vector2i = AreasS.size_of(a)
		var t: Array = []
		var ore: Array = []
		var plain: Array = []
		for y in s.y:
			for x in s.x:
				var c := Vector2i(x, y)
				var ch: String = AreasS.ground(a, c)
				if ch == "t" and WoodS.choppable(a, c):
					t.append(c)
				elif ch == "R":
					ore.append(c)
				elif ch == "r":
					plain.append(c)
		trees[a] = t
		rocks[a] = ore + plain


# =====================================================================
# one run
# =====================================================================

func _run(s: String) -> String:
	strat = s
	rng.seed = int(opts["seed"])
	seed(int(opts["seed"]))  # the game's own randf() calls (perk rolls, rain inside end_day)
	G.new_game()
	G.paused = true
	G.endless = true  # "Keep playing" after day 14
	CombatS.reset()
	jl = JunL.new()
	reached = {}
	for k in SKILL_IDS:
		reached[k] = {}
	perk_log = []
	rows = []
	events = {}
	print("\n=== %s: %d days, seed %d, perks %s ===" % [s, opts["days"], opts["seed"], "on" if opts["perks"] else "off"])
	var gold14 := -1
	for d in opts["days"]:
		G.minute = 6 * 60
		area = "farm"
		today = {"day": G.day, "season": G.season(), "rain": G.rain, "gold0": G.gold, "spent": 0, "other": 0,
			"restored": 0, "energy0": G.energy}
		for a in ACTS:
			today[a] = 0
		if opts["perks"]:
			_learn_perks()
		today["energy0"] = G.energy  # Woodland Lungs etc. top you up when learned
		call("_day_" + s)
		_go("farm")
		var keep: Array = KEEP.get(s, [0, 0, 0])
		_ship_all(keep[0], keep[1], keep[2])
		today["used"] = int(today["energy0"]) + int(today["restored"]) - G.energy
		var before: int = G.gold
		G.end_day(false)
		today["pay"] = G.gold - before
		# Rain for tomorrow, from the run's own RNG (end_day rolled its own; replace it).
		G.rain = G.day > 2 and rng.randf() < 0.22
		for k in G.field:
			G.field[k]["water"] = G.rain
		if G.shop_pumpkin and not events.has("pumpkin seeds"):
			events["pumpkin seeds"] = int(today["day"])
		if G.npc["quest"] == "done" and not events.has("carrot favor"):
			events["carrot favor"] = int(today["day"])
		var low := 100
		for id in ["juniper"] + CastS.ids():
			low = mini(low, int(G.memory_of(id).friendship))
		if low >= 60 and not events.has("everyone 3 hearts"):
			events["everyone 3 hearts"] = int(today["day"])
		if low >= 100 and not events.has("everyone 5 hearts"):
			events["everyone 5 hearts"] = int(today["day"])
		_record_day()
		if int(today["day"]) == 14:
			gold14 = G.gold
	_write_csv(s)
	return _summary(s, gold14)


func _record_day() -> void:
	var st: Dictionary = G.skills
	var row := {"day": today["day"], "season": today["season"], "rain": today["rain"], "gold": G.gold,
		"earned": int(today["pay"]) + int(today["other"]), "spent": today["spent"], "energy_used": today["used"],
		"player_level": st["level"], "player_xp": st["xp"], "sp": st["sp"], "unspent": SK.unspent()}
	var acts: PackedStringArray = []
	for a in ACTS:
		row[a] = today[a]
		if int(today[a]) > 0:
			acts.append("%s %d" % [a, today[a]])
	var parts: PackedStringArray = []
	for k in SKILL_IDS:
		var lv: int = int(st["skills"][k]["level"])
		row[k + "_level"] = lv
		row[k + "_xp"] = int(st["skills"][k]["xp"])
		parts.append("%s %2d (%3d/%3d)" % [SHORT[k], lv, row[k + "_xp"], SK.skill_need(lv)])
		for m in MILESTONES:
			if lv >= m and not reached[k].has(m):
				reached[k][m] = int(today["day"])
	rows.append(row)
	print("D%02d %-6s %s gold %6d  +%5d -%4d  E %3d | %s | Lv %2d  pts %2d | %s" % [row["day"], row["season"],
		"R" if row["rain"] else " ", row["gold"], row["earned"], row["spent"], row["energy_used"],
		" | ".join(parts), row["player_level"], row["unspent"], ", ".join(acts)])


func _write_csv(s: String) -> void:
	var cols := ["day", "season", "rain", "gold", "earned", "spent", "energy_used"]
	for k in SKILL_IDS:
		cols.append(k + "_level")
		cols.append(k + "_xp")
	cols.append_array(["player_level", "player_xp", "sp", "unspent"])
	cols.append_array(ACTS)
	var f := FileAccess.open("/tmp/sim_%s.csv" % s, FileAccess.WRITE)
	f.store_line(",".join(cols))
	for r in rows:
		var vals: PackedStringArray = []
		for c in cols:
			vals.append(str(int(r[c])) if typeof(r[c]) == TYPE_BOOL else str(r[c]))
		f.store_line(",".join(vals))
	f.close()


func _summary(s: String, gold14: int) -> String:
	var parts: PackedStringArray = []
	for k in SKILL_IDS:
		var ms: PackedStringArray = []
		for m in MILESTONES:
			ms.append("L%d d%s" % [m, str(reached[k][m]) if reached[k].has(m) else "-"])
		parts.append("%s %s" % [SHORT[k], " ".join(ms)])
	var earned := 0
	for r in rows:
		earned += int(r["earned"])
	var goal := "n/a (run < 14 days)" if gold14 < 0 else ("MET" if gold14 >= G.GOAL else "missed")
	# Greedy strategies reinvest every morning, so day-14 gold can dip below what they held earlier.
	var peak := 0
	for r in rows:
		if int(r["day"]) <= 14:
			peak = maxi(peak, int(r["gold"]))
	var used := 0
	for r in rows:
		used += int(r["energy_used"])
	var line := "%-8s gold d14 %s (peak by d14 %d)  d%d %d  earned %d  goal(1500g by d14) %s  avg E/day %d  player Lv %d\n         %s" % [s,
		str(gold14) if gold14 >= 0 else "-", peak, opts["days"], G.gold, earned, goal, used / maxi(1, rows.size()),
		int(G.skills["level"]), " | ".join(parts)]
	print("--- summary ---")
	print(line)
	if opts["perks"]:
		print("perks: " + (", ".join(perk_log) if not perk_log.is_empty() else "none"))
	var ev: PackedStringArray = []
	for e in events:
		ev.append("%s d%d" % [e, events[e]])
	var tot: PackedStringArray = []
	for a in ACTS:
		var n := 0
		for r in rows:
			n += int(r[a])
		if n > 0:
			tot.append("%s %d" % [a, n])
	var hearts: PackedStringArray = []
	for id in ["juniper"] + CastS.ids():
		hearts.append("%s %d (%d)" % [id, G.hearts_of(id), G.memory_of(id).friendship])
	print("hearts (friendship): " + ", ".join(hearts))
	print("events: " + (", ".join(ev) if not ev.is_empty() else "none"))
	print("totals: " + ", ".join(tot))
	print("csv: /tmp/sim_%s.csv" % s)
	return line


## Greedy perk buying, cheapest first. SP only goes to the strategy's focus trees; any tree's own
## points can be spent in that tree.
func _learn_perks() -> void:
	var focus: Array = FOCUS[strat]
	while true:
		var best := {}
		for id in SK.perks():
			var p: Dictionary = SK.perk(id)
			if SK.why_not(id) != "":
				continue
			if not focus.has(p["skill"]) and int(G.skills["points"][p["skill"]]) < int(p["cost"]):
				continue
			if best.is_empty() or _cheaper(p, best):
				best = p
		if best.is_empty() or not SK.learn(best["id"]):
			return
		perk_log.append("%s@d%d" % [String(best["id"]), G.day])


func _cheaper(a: Dictionary, b: Dictionary) -> bool:
	if int(a["cost"]) != int(b["cost"]):
		return int(a["cost"]) < int(b["cost"])
	if int(a["row"]) != int(b["row"]):
		return int(a["row"]) < int(b["row"])
	return String(a["id"]) < String(b["id"])


# =====================================================================
# time and travel
# =====================================================================

func _walk(tiles: float) -> void:
	G.minute += int(ceil(tiles * 60.0 / TILES_PER_HOUR))
	# Same as ExplorationSkill.on_walked, but with the run's RNG for Forager finds.
	var d: Dictionary = SK.data("exploration")
	d["walk_px"] = float(d.get("walk_px", 0.0)) + tiles * 16.0
	var chunk: float = 16.0 * ES.WALK_TILES
	while float(d["walk_px"]) >= chunk:
		d["walk_px"] = float(d["walk_px"]) - chunk
		ES.gain(ES.XP["walk"], "walking")
		var g0: int = G.gold
		ES.forage(rng)
		today["other"] = int(today["other"]) + G.gold - g0


func _dist(a: String, b: String) -> int:
	var i := ROUTE.find(a)
	var j := ROUTE.find(b)
	var n := 0
	for k in range(mini(i, j), maxi(i, j)):
		n += int(LEG[ROUTE[k]])
	return n


func _go(to: String) -> void:
	while area != to:
		var i := ROUTE.find(area)
		var nxt: String = ROUTE[i + (1 if ROUTE.find(to) > i else -1)]
		_walk(LEG[ROUTE[mini(i, ROUTE.find(nxt))]])
		area = nxt
		ES.on_area_entered(nxt)


func _mins(tiles: int) -> int:
	return int(ceil(tiles * 60.0 / TILES_PER_HOUR))


## Game minutes it takes to walk home from here.
func _home_time() -> int:
	return _mins(_dist(area, "farm"))


## Is there time for `m` more minutes of work and the walk home before bed?
func _time_for(m: int) -> bool:
	return G.minute + m + _home_time() <= BED


# =====================================================================
# farming
# =====================================================================

func _crop_days_ok(crop: String) -> int:
	## Watered nights available for a crop planted today: to the end of its seasons and of the run.
	var h: int = G.days_left_in_season()
	var d: int = G.day + G.days_left_in_season() + 1
	while G.in_season(crop, G.season_of(d)) and d <= int(opts["days"]):
		h += G.DAYS_PER_SEASON
		d += G.DAYS_PER_SEASON
	return mini(h, int(opts["days"]) - G.day)


func _crop_score(crop: String, mode: String) -> float:
	if not G.in_season(crop):
		return -1.0
	var cycles := _crop_days_ok(crop) / int(G.CROPS[crop]["days"])
	if cycles <= 0:
		return -1.0
	var profit: float = G.sell_price(crop) - SS.price(int(G.CROPS[crop]["seed"]))
	if mode == "gifts":
		return _gift_value(crop) * 10.0 + profit / 100.0
	return cycles * profit + profit / 1000.0


## Best friendship one of this item would give any villager today (0 if nobody cares).
func _gift_value(item: String) -> int:
	var best := 0
	for id in ["juniper"] + CastS.ids():
		var g: Dictionary = _gift_entry(id, item)
		best = maxi(best, int(g.get("friend", 0)))
	return best


func _gift_entry(id: String, item: String) -> Dictionary:
	var gifts: Dictionary = JunL.GIFTS if id == "juniper" else CastS.FOLK[id]["gifts"]
	if gifts.has(item):
		return gifts[item]
	if FishS.FISH.has(item):
		return gifts.get("fish", {})
	if G.CROPS.has(item):
		return (JunL.GIFT_DEFAULT if id == "juniper" else FolkL.GIFT_DEFAULT)
	return {}


## The morning round: harvest, water, clear, buy and plant. max_tiles caps how much of the field
## is used; mode "profit" picks the best money crop, "gifts" the crops villagers love.
func _farm(max_tiles: int, mode: String, keep_energy: int) -> void:
	_walk(10)
	# Harvest everything ripe.
	for c in field_tiles:
		var f = G.field.get(G.key(c))
		if f != null and G.crop_ready(f):
			G.inv[f["crop"]] += 1
			var e0: int = G.energy
			FS.on_harvest(f["crop"])
			today["harvest"] += 1
			today["restored"] = int(today["restored"]) + maxi(0, G.energy - e0)
			f["crop"] = ""
			f["age"] = 0
			G.minute += T_FIELD
	# Water what is growing.
	for c in field_tiles:
		var f = G.field.get(G.key(c))
		if f != null and f["crop"] != "" and not f["water"]:
			if not _water(c, keep_energy):
				break
	# Clear withered plants.
	for c in field_tiles:
		var f = G.field.get(G.key(c))
		if f != null and f.get("dead", false) and G.energy - FS.till_cost(1) >= keep_energy:
			if G.spend(FS.till_cost(1)):
				f.erase("dead")
				FS.on_clear()
				G.minute += T_FIELD
	# Plan what to plant: tiles already tilled and empty first, then new tiles if energy allows.
	var used := 0
	var empty: Array = []
	var fresh: Array = []
	for c in field_tiles:
		var f = G.field.get(G.key(c))
		if f == null:
			fresh.append(c)
		elif f["crop"] != "" or f.get("dead", false):
			used += 1
		else:
			empty.append(c)
	var room := maxi(0, max_tiles - used)
	var spare: int = G.energy - keep_energy
	var slots: Array = []
	for c in empty:
		if slots.size() < room and spare >= (0 if G.field[G.key(c)]["water"] else 1):
			slots.append(c)
			spare -= 0 if G.field[G.key(c)]["water"] else 1
	var till: int = FS.till_cost(2) + (0 if G.rain else 1)
	for c in fresh:
		if slots.size() < room and spare >= till:
			slots.append(c)
			spare -= till
	if slots.is_empty():
		return
	var seeds := _seeds_for(slots.size(), mode)
	for c in slots:
		if seeds.is_empty():
			break
		var crop: String = seeds.pop_front()
		var k: String = G.key(c)
		if not G.field.has(k):
			if not G.spend(FS.till_cost(2)):
				break
			G.field[k] = {"water": G.rain, "crop": "", "age": 0}
			FS.on_till()
			G.minute += T_FIELD
		G.inv[crop + "_seed"] -= 1
		G.field[k]["crop"] = crop
		G.field[k]["age"] = 0
		FS.on_plant()
		G.minute += T_FIELD
		if not G.field[k]["water"]:
			_water(c, 0)


func _water(c: Vector2i, keep_energy: int) -> bool:
	var f: Dictionary = G.field[G.key(c)]
	if f["water"]:
		return true
	if G.water <= 0:
		G.water = G.max_water
		G.minute += T_REFILL
	var free: bool = FS.free_pour()
	if not free and (G.energy - 1 < keep_energy or not G.spend(1)):
		return false
	f["water"] = true
	if not free:
		G.water -= 1
	FS.on_water(c, Vector2i(0, 1))  # facing down: Wide Spray waters the tiles left and right
	G.minute += T_FIELD
	return true


## Seeds for n tiles, best first: seeds you hold, then buys at the stall (5 or 1 a click, like the shop).
## "profit": the best money crop, then the next if gold runs short. "gifts": the crops villagers
## love, spread evenly. Juniper's carrot favor, while it's on, gets three tiles first.
func _seeds_for(n: int, mode: String) -> Array:
	if G.minute < 8 * 60:
		G.minute = 8 * 60  # the stall opens at 8
	var crops: Array = G.CROPS.keys().filter(func(c): return _crop_score(c, mode) > 0.0 and (c != "pumpkin" or G.shop_pumpkin or int(G.inv["pumpkin_seed"]) > 0))
	crops.sort_custom(func(a, b): return _crop_score(a, mode) > _crop_score(b, mode))
	var plan: Array = []  # [crop, most tiles]
	if G.npc["quest"] == "active" and crops.has("carrot"):
		plan.append(["carrot", maxi(0, 3 - int(G.inv["carrot"]) - _planted("carrot"))])
	if mode == "gifts":
		var loved: Array = crops.filter(func(c): return _gift_value(c) >= 16)
		for c in loved:
			plan.append([c, int(ceil(float(n) / loved.size()))])
	for c in crops:
		plan.append([c, n])
	var out: Array = []
	var used := {}
	for pc in plan:
		var c: String = pc[0]
		var take: int = mini(int(pc[1]), n - out.size())
		var held: int = mini(take, int(G.inv[c + "_seed"]) - int(used.get(c, 0)))
		for i in maxi(0, held):
			out.append(c)
		used[c] = int(used.get(c, 0)) + maxi(0, held)
		take -= maxi(0, held)
		while take > 0:
			var q := 5 if take >= 5 else 1
			var g0: int = G.gold
			if not G.buy_seeds(c, q):
				if q == 1 or not G.buy_seeds(c, 1):
					break
				q = 1
			today["spent"] = int(today["spent"]) + g0 - G.gold
			for i in q:
				out.append(c)
			used[c] = int(used.get(c, 0)) + q
			take -= q
		if out.size() >= n:
			break
	return out


func _planted(crop: String) -> int:
	var n := 0
	for k in G.field:
		if G.field[k]["crop"] == crop:
			n += 1
	return n


# =====================================================================
# villagers
# =====================================================================

## Say hello, chat `chats` times, hand in Juniper's favor if ready, and give the best gift you carry.
func _visit(id: String, chats: int, gift: bool) -> void:
	_walk(10)
	if G.minute < 9 * 60:
		G.minute = 9 * 60
	var n: Dictionary = G.state_of(id)
	if n["talked_day"] != G.day:
		n["talked_day"] = G.day
		if id == "juniper":
			G.befriend(SS.talk_friend(4))
		else:
			G.befriend_id(id, SS.talk_friend(4))
		SS.on_talk(id)
	if id == "juniper":
		jl.greet()
	else:
		FolkL.greet(id)
	for i in chats:
		SS.on_chat(id)
		if id != "juniper":
			FolkL.chat(id)
			continue
		var r: Dictionary = jl.chat()
		if r["event"] == "quest_offer":
			G.npc["quest"] = "active"
			G.remember("You asked %s to bring you 3 carrots for soup, and they said yes." % G.PLAYER_NAME, "quest")
	if id == "juniper" and G.npc["quest"] == "active" and G.inv["carrot"] >= 3:
		# main._on_quest_done
		G.inv["carrot"] -= 3
		var pay: int = SS.quest_gold(150)
		G.gold += pay
		today["other"] = int(today["other"]) + pay
		G.befriend(16)
		G.npc["quest"] = "done"
		SS.on_quest("juniper")
		G.remember("%s brought you the 3 carrots you asked for. You paid them %d gold." % [G.PLAYER_NAME, pay], "questdone")
	while gift and SS.can_gift(n):
		var item := _best_gift(id)
		if item == "":
			break
		if id == "juniper":
			jl.gift(item)
		else:
			FolkL.gift(id, item)
		today["gifts"] += 1


## The item you carry this villager likes most (liked or loved only), cheapest on ties; "" if none.
func _best_gift(id: String) -> String:
	var best := ""
	var best_f := 5
	var gifts := {}
	for k in G.CROPS:
		gifts[k] = true
	for k in G.GOODS:
		gifts[k] = true
	gifts["fish"] = true
	for k in G.giftable(gifts):
		var f := int(_gift_entry(id, k).get("friend", 0))
		if f > best_f or (f == best_f and best != "" and _value(k) < _value(best)):
			best = k
			best_f = f
	return best


func _value(k: String) -> int:
	return ES.fish_price(int(FishS.FISH[k]["sell"])) if FishS.FISH.has(k) else G.sell_price(k)


func _visit_all(chats: int, gift: bool) -> void:
	_go("farm")
	_visit("juniper", chats, gift)
	for id in CastS.ids():
		_visit(id, chats, gift)


# =====================================================================
# wood and fish
# =====================================================================

## Chop standing trees here (farm first, then the forest) until energy drops to `stop`.
func _chop(stop: int) -> void:
	for a in ["farm", "forest"]:
		if a == "forest":
			if not _time_for(_mins(_dist(area, "forest")) + 60):
				return
		for c in trees[a]:
			if G.energy - ES.chop_energy(WoodS.ENERGY) < stop or not _time_for(15):
				return
			if WoodS.is_stump(a, c):
				continue
			if area != a:
				_go(a)
			_walk(6)
			while not WoodS.is_stump(a, c):
				if G.energy - ES.chop_energy(WoodS.ENERGY) < stop:
					return
				var r: Dictionary = WoodS.chop(a, c)
				G.minute += T_SWING
				if r["felled"]:
					today["trees"] += 1
				if r["msg"] == "":
					return  # too tired


## Expected gold of one cast at a spot right now.
func _cast_value(spot: String) -> float:
	var season: String = FishS.current_season()
	var opts_: Array = FishS.biting(spot, G.minute, season, G.rain and season != "winter")
	var tot := 0.0
	var val := 0.0
	for o in opts_:
		tot += float(o[1])
		val += float(o[1]) * ES.fish_price(int(FishS.FISH[o[0]]["sell"])) * _catch_chance(int(FishS.FISH[o[0]]["level"]))
	return val / tot if tot > 0.0 else 0.0


func _catch_chance(level: int) -> float:
	return minf(0.98, float(CATCH[clampi(level, 1, 3)]) + (0.10 if SK.bonus("explore_fishing_ease") > 0.0 else 0.0))


## Fish at the better of the farm pond and the town river until energy drops to `stop` or it's bedtime.
func _fish(stop: int) -> void:
	while true:
		var season: String = FishS.current_season()
		var winter := season == "winter"
		var cost: int = ES.cast_energy(FishS.CAST_ENERGY) + (ES.ice_energy(FishS.ICE_EXTRA) if winter else 0)
		if G.energy - cost < stop or not _time_for(T_CAST + 20):
			return
		if area != "farm" and area != "town":
			_go("town")
		# Stay put unless the other spot is clearly better (walking there costs time).
		var vp := _cast_value("pond")
		var vr := _cast_value("river")
		if area == "farm" and vr > vp * 1.15:
			_go("town")
		elif area == "town" and vp > vr * 1.15:
			_go("farm")
		var spot := "pond" if area == "farm" else "river"
		var rain: bool = G.rain and not winter
		var id: String = FishS.pick(spot, G.minute, season, rain, rng)
		if id == "":
			return
		if not G.spend(cost):
			return
		ES.on_cast()
		today["casts"] += 1
		G.minute += T_CAST
		var f: Dictionary = FishS.FISH[id]
		if rng.randf() < _catch_chance(int(f["level"])):
			FishS.add_catch(G.fishing, id)  # main._on_fish_done
			ES.on_catch(int(f["level"]))
			today["fish"] += 1


## main._ship + "ship all wood", keeping `keep` of each giftable crop, `keep_fish` fish and `keep_wood` wood.
func _ship_all(keep := 0, keep_fish := 0, keep_wood := 0) -> void:
	for k in G.CROPS:
		var hold: int = mini(int(G.inv[k]), keep if _gift_value(k) >= 9 else 0)
		G.bin[k] += int(G.inv[k]) - hold
		G.inv[k] = hold
	var held := {}
	var left := keep_fish
	for k in G.fishing["bag"].keys():
		if left <= 0:
			break
		var q: int = mini(left, int(G.fishing["bag"][k]))
		held[k] = q
		left -= q
	for k in held:
		G.fishing["bag"][k] = int(G.fishing["bag"][k]) - int(held[k])
	FishS.ship_bag(G.fishing)
	for k in held:
		G.fishing["bag"][k] = held[k]
	MineS.ship_all()
	var w: int = maxi(0, int(G.inv["wood"]) - keep_wood)
	G.inv["wood"] -= w
	G.bin["wood"] += w


# =====================================================================
# training dummy and the mine
# =====================================================================

func _dummy(max_swings: int, stop: int) -> void:
	_walk(8)
	for i in max_swings:
		if CS.dummy_xp_left() <= 0 or G.energy - CS.swing_energy() < stop:
			return
		var r: Dictionary = CombatS.bonk_dummy(rng)
		if not r["ok"]:
			return
		today["dummy"] += 1
		if i % 2 == 0:
			G.minute += 1


## One fight with a foe of `kind` (approximation of monsters.gd, see the header). Returns false if
## you ran out of energy (knocked out).
func _fight(kind: String) -> bool:
	var k: Dictionary = MonS.KINDS[kind]
	var hp: int = int(k["hp"])
	G.minute += 3
	var bumps := 3 if k.get("boss", false) else (1 if rng.randf() < float(BUMP.get(kind, 0.5)) else 0)
	while hp > 0:
		var cost: int = CS.swing_energy()
		if cost > 0 and not G.spend(cost):
			return _knocked_out()
		var r: Dictionary = CombatS.roll_damage(10.0, rng)  # the pickaxe hits for 10 (monsters.try_hit)
		hp -= int(r["damage"])
		CS.on_hit(kind, r["crit"], r["finisher"])
		G.minute += 1
		if bumps > 0 and rng.randf() < 0.5:
			bumps -= 1
			if not _bump(kind):
				return false
	while bumps > 0:
		bumps -= 1
		if not _bump(kind):
			return false
	var res: Dictionary = CS.on_defeat(kind, k.get("boss", false))
	today["fights"] += 1
	var heal := int(round(float(res.get("heal", 0.0)) * 10.0))
	if heal > 0:
		var e0: int = G.energy
		G.energy = mini(G.max_energy, G.energy + heal)
		today["restored"] = int(today["restored"]) + G.energy - e0
	var drop: Array = k["drop"]
	if rng.randf() < float(drop[1]):
		MineS.give(drop[0], 1)
	return true


func _bump(kind: String) -> bool:
	if rng.randf() < DODGE:
		CS.on_dodge(false)
		return true
	var dmg0: int = int(MonS.KINDS[kind]["dmg"])
	var h: Dictionary = CS.on_hurt(float(dmg0), float(G.energy))
	G.energy = maxi(0, G.energy - int(round(float(h.get("damage", dmg0)))))
	if G.energy <= 0:
		return _knocked_out()
	return true


func _knocked_out() -> bool:
	for id in MineS.ITEMS:
		var q := int(G.inv.get(id, 0))
		if q > 0:
			G.inv[id] = q - ceili(q / 2.0)
	G.energy = 15
	G.minute = mini(G.minute + 60, G.PASS_OUT_MINUTE - 10)
	area = "forest"
	today["ko"] += 1
	return false


## A day in the mine on floor `fl`: fight what's there (while energy > fight_floor), break rocks
## (ore first) until energy runs down to `stop`, then go home.
func _mine_day(fl: int, fight_floor: int, stop: int) -> void:
	var a := "cave%d" % fl
	if not _time_for(_mins(_dist(area, a)) * 2 + 120):
		return
	_go(a)
	var foes: Array = []
	for s in MonS.SPAWNS.get(a, []):
		for i in s[1]:
			foes.append(s[0])
	var cap := foes.size()
	var next_spawn: int = G.minute + 62
	var ri := 0
	var list: Array = rocks[a]
	while _time_for(10):
		if G.minute >= next_spawn:
			next_spawn += 62
			if foes.size() < cap:
				var kinds: Array = MonS.SPAWNS[a].filter(func(s): return not MonS.KINDS[s[0]].get("boss", false))
				foes.append(kinds[rng.randi_range(0, kinds.size() - 1)][0])
		if not foes.is_empty() and G.energy > fight_floor:
			if not _fight(foes.pop_front()):
				return
			continue
		while ri < list.size() and MineS.is_broken(a, list[ri]):
			ri += 1
		if ri >= list.size() or G.energy - MineS.PICK_ENERGY < stop:
			return
		_walk(4)
		while not MineS.is_broken(a, list[ri]):
			if G.energy - MineS.PICK_ENERGY < stop:
				return
			var r: Dictionary = MineS.swing(a, list[ri], rng)
			G.minute += T_SWING
			if r["broke"]:
				today["rocks"] += 1
			if r["msg"] == "":
				return


# =====================================================================
# strategies (one day each; start on the farm at 6 AM, end on the farm)
# =====================================================================

## Whole field on the best money crop; says hello to Juniper at the stall (she gives the pumpkin
## seeds at 2 hearts and the carrot favor). Spare energy is left unused: that's what a pure farmer has.
func _day_farmer() -> void:
	_farm(field_tiles.size(), "profit", 0)
	_visit("juniper", 1, false)


## Chop until half the energy is gone, then fish. Scouts the forest and the mine once (day 2)
## for the new-place XP, like a curious explorer.
func _day_explorer() -> void:
	_chop(G.max_energy / 2)
	if G.day == 2:
		_go("cave5")
	_fish(0)


## The dummy until its daily XP cap, then the deepest floor its combat level can take
## (floor = combat level / 2, 1..5): fight, then mine ore and rocks.
func _day_fighter() -> void:
	_dummy(80, 40)
	var fl := clampi(int(ceil(SK.skill_level("combat") / 2.0)), 1, 5)
	_mine_day(fl, 20, 0)


## A small gift garden (12 tiles of what villagers love), everyone visited and chatted up 3 times
## with a gift each, then fishing for more gifts (Bram loves fish). Keeps gift stock, ships the rest.
func _day_talker() -> void:
	_farm(12, "gifts", 20)
	_visit_all(SS.CHAT_CAP, true)
	_fish(0)


## Field for money, a hello + chat + gift for everyone, a few dummy swings, then chop and fish.
func _day_mixed() -> void:
	_farm(field_tiles.size(), "profit", 30)
	_visit_all(1, true)
	_dummy(10, 30)
	_chop(G.energy / 2)
	_fish(0)
