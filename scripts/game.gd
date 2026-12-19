## Global game state and rules. Loaded as the autoload "Game".
## Everything that is a RULE lives here (time, energy, crops, money, saving).
## Drawing and input live in main.gd / world.gd / hud.gd.
extends Node

signal changed
signal toast(text: String)
signal day_ended(summary: Dictionary)
## Game events for feature systems (quests, bounties...). Use notify(). Names: Hooks.EVENTS.
signal event(name: String, data: Dictionary)

const DAYS := 14
const GOAL := 1500
const SECONDS_PER_TICK := 4.0  # real seconds per 10 game minutes (a day is about 8 minutes)
const PASS_OUT_MINUTE := 26 * 60  # 2 AM
const PLAYER_NAME := "Nessa"  # what villagers call the player; change freely
const SAVE_PATH := "user://farm_save.json"
const SAVE_VERSION := 1

## Seasons. A year is 4 seasons of DAYS_PER_SEASON days (the 14-day demo is spring and summer).
## Set it to 28 for a Stardew-length year. At the start of a new season, crops that don't grow
## in it wither.
const DAYS_PER_SEASON := 7
const SEASONS := ["spring", "summer", "fall", "winter"]
## Pumpkin is Juniper's grandmother's heirloom, so it grows in every season but winter
## (the story's pumpkin beats can happen in spring).
const CROPS := {
	"radish": {"name": "Radish", "days": 3, "seed": 15, "sell": 40, "seasons": ["spring", "fall"]},
	"carrot": {"name": "Carrot", "days": 4, "seed": 25, "sell": 70, "seasons": ["spring", "fall"]},
	"pumpkin": {"name": "Pumpkin", "days": 6, "seed": 80, "sell": 260, "seasons": ["spring", "summer", "fall"]},
	"strawberry": {"name": "Strawberry", "days": 5, "seed": 40, "sell": 120, "seasons": ["spring"]},
	"tomato": {"name": "Tomato", "days": 4, "seed": 30, "sell": 85, "seasons": ["summer"]},
	"sunflower": {"name": "Sunflower", "days": 5, "seed": 35, "sell": 110, "seasons": ["summer", "fall"]},
	"melon": {"name": "Melon", "days": 6, "seed": 70, "sell": 230, "seasons": ["summer"]},
	"corn": {"name": "Corn", "days": 5, "seed": 45, "sell": 130, "seasons": ["summer", "fall"]},
	"eggplant": {"name": "Eggplant", "days": 4, "seed": 35, "sell": 95, "seasons": ["fall"]},
	"kale": {"name": "Kale", "days": 3, "seed": 20, "sell": 55, "seasons": ["winter"]},
}
## Hotbar tools. The seed slots after them change with the season (see rebuild_slots()).
const TOOLS := [
	{"id": "hoe", "name": "Hoe"},
	{"id": "can", "name": "Watering can"},
]
## More tools (axe, fishing rod). They come right after TOOLS, so every tool keeps its key all year.
const TOOLS_END := [
	{"id": "axe", "name": "Axe"},
	{"id": "rod", "name": "Fishing rod"},
	{"id": "pick", "name": "Pickaxe"},
]
## The hotbar: TOOLS, TOOLS_END, this season's seeds, then any out-of-season seeds you're holding.
var SLOTS: Array = []
## Things you can ship that aren't crops: id -> name and price. See wood.gd for chopping.
const GOODS := {
	"wood": {"name": "Wood", "sell": 8, "gift": "a bundle of firewood"},
	# From the forest and the Old Mine (mine.gd, monsters.gd):
	"stone": {"name": "Stone", "sell": 2, "gift": "a smooth stone"},
	"copper": {"name": "Copper Ore", "sell": 15, "gift": "a lump of copper ore"},
	"iron": {"name": "Iron Ore", "sell": 30, "gift": "a chunk of iron ore"},
	"amethyst": {"name": "Amethyst", "sell": 120, "gift": "a glittering amethyst"},
	"fossil": {"name": "Fossil", "sell": 80, "gift": "an old fossil"},
	"old_coin": {"name": "Old Coin", "sell": 50, "gift": "a tarnished old coin"},
	"scrap": {"name": "Scrap Metal", "sell": 5, "gift": "a bit of scrap metal"},
	"jelly": {"name": "Slime Jelly", "sell": 12, "gift": "a wobbly blob of slime jelly"},
	# From the town forge (smithing.gd):
	"copper_bar": {"name": "Copper Bar", "sell": 45, "gift": "a bright copper bar"},
	"iron_bar": {"name": "Iron Bar", "sell": 90, "gift": "a solid iron bar"},
	"sprinkler": {"name": "Sprinkler", "sell": 150, "gift": "a little copper sprinkler"},
}

var day: int
var minute: int
var gold: int
var energy: int
var max_energy: int
var water: int
var max_water: int
var sel: int
var inv: Dictionary
var bin: Dictionary
var field: Dictionary  # "x,y" -> {"water": bool, "crop": String ("" = none), "age": int}
var trees: Dictionary  # chopped trees and stumps, see wood.gd
var rain: bool
var shop_pumpkin: bool
var over: bool
var endless: bool
var stats: Dictionary
## Juniper's game-side state. Her friendship and facts live in juniper_memory
## (the AI module's VillagerMemory), so the model and the scripted lines read the same thing.
var npc: Dictionary
var juniper_memory: VillagerMemory
## The other villagers (see cast.gd): id -> {met, talked_day, gift_day, chat_idx, log}
## and id -> VillagerMemory. Juniper stays in npc / juniper_memory above.
var folk: Dictionary
var folk_memory: Dictionary
## Gossip (see gossip.gd): rumors going around town, and which news each villager already told the player.
var rumors: Array
var rumor_seq: int
var told: Dictionary
## Fishing (see fishing.gd): {"bag": fish id -> count, "bin": shipped tonight, "caught": all-time count}
var fishing: Dictionary
## Broken rocks in the forest and the Old Mine (see mine.gd).
var mine: Dictionary
## Player level, SP, use-based skills and learned perks (see skills.gd).
var skills: Dictionary
## Saved state of feature systems, one key per system (see hooks.gd: Hooks.state(id)).
var ext: Dictionary

var paused := false
var _clock := 0.0


func _ready() -> void:
	if not load_game():
		new_game()


func new_game() -> void:
	day = 1
	minute = 6 * 60
	gold = 200
	energy = 100
	max_energy = 100
	water = 20
	max_water = 20
	sel = 0
	inv = {}
	bin = {}
	for c in CROPS:
		inv[c + "_seed"] = 0
		inv[c] = 0
		bin[c] = 0
	for g in GOODS:
		inv[g] = 0
		bin[g] = 0
	inv["radish_seed"] = 10
	field = {}
	trees = {}
	rain = false
	shop_pumpkin = false
	over = false
	endless = false
	stats = {"shipped": 0, "earned": 0, "felled": 0}
	npc = {"met": false, "talked_day": 0, "gift_day": 0, "quest": "none", "seed_gift": false, "chat_idx": 0, "log": []}
	juniper_memory = VillagerMemory.new()
	folk = {}
	folk_memory = {}
	for id in Cast.ids():
		folk[id] = {"met": false, "talked_day": 0, "gift_day": 0, "chat_idx": 0, "log": []}
		folk_memory[id] = VillagerMemory.new()
	rumors = []
	rumor_seq = 0
	told = {}
	fishing = Fishing.new_state()
	mine = Mine.new_state()
	skills = Skills.new_state()
	ext = {}
	var story = get_node_or_null("/root/Story")
	if story:
		story.reset()
	_clock = 0.0
	rebuild_slots()
	changed.emit()


# ---------- clock ----------

func _process(delta: float) -> void:
	if paused or over:
		return
	_clock += delta
	while _clock >= SECONDS_PER_TICK:
		_clock -= SECONDS_PER_TICK
		minute += 10
		if minute == 24 * 60:
			toast.emit("It's midnight. Get to bed before 2 AM.")
		if minute >= PASS_OUT_MINUTE:
			end_day(true)
			return
		changed.emit()


func fmt_time() -> String:
	var h := (minute / 60) % 24
	var ap := "AM" if h < 12 else "PM"
	h = h % 12
	if h == 0:
		h = 12
	return "%d:%02d %s" % [h, minute % 60, ap]


func time_of_day() -> String:
	if minute < 12 * 60:
		return "morning"
	if minute < 17 * 60:
		return "afternoon"
	if minute < 21 * 60:
		return "evening"
	return "late at night"


# ---------- seasons ----------

func season_of(d: int) -> String:
	return SEASONS[((d - 1) / DAYS_PER_SEASON) % SEASONS.size()]


## "spring", "summer", "fall" or "winter".
func season() -> String:
	return season_of(day)


func season_name() -> String:
	return season().capitalize()


## 1 to DAYS_PER_SEASON.
func day_of_season() -> int:
	return (day - 1) % DAYS_PER_SEASON + 1


func days_left_in_season() -> int:
	return DAYS_PER_SEASON - day_of_season()


func in_season(crop: String, s: String = "") -> bool:
	return (s if s != "" else season()) in CROPS[crop]["seasons"]


## "Summer and Fall"
func seasons_text(crop: String) -> String:
	var names: PackedStringArray = []
	for s in CROPS[crop]["seasons"]:
		names.append(String(s).capitalize())
	return " and ".join(names) if names.size() <= 2 else ", ".join(names.slice(0, -1)) + " and " + names[-1]


## Rebuild the hotbar for the season, keeping the same item selected if it's still there.
func rebuild_slots() -> void:
	var keep: String = SLOTS[sel]["id"] if sel >= 0 and sel < SLOTS.size() else ""
	# Tools first, so they keep the same number keys all year. (duplicate(): TOOLS + TOOLS_END is folded
	# into one shared constant array by GDScript, and appending to it would grow it every call.)
	var out: Array = TOOLS.duplicate()
	out.append_array(TOOLS_END)
	var held: Array = []
	for c in CROPS:
		var s := {"id": c + "_seed", "name": CROPS[c]["name"] + " seeds", "crop": c}
		if in_season(c):
			out.append(s)
		elif int(inv.get(c + "_seed", 0)) > 0:
			held.append(s)
	out.append_array(held)
	SLOTS = out
	sel = clampi(sel, 0, SLOTS.size() - 1)
	for i in SLOTS.size():
		if SLOTS[i]["id"] == keep:
			sel = i


func npc_out() -> bool:
	return minute < 21 * 60


func shop_open() -> bool:
	return minute >= 8 * 60 and minute < 18 * 60


# ---------- helpers ----------

static func key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


func spend(cost: int) -> bool:
	if energy < cost:
		toast.emit("You're too tired. Time for bed.")
		return false
	energy -= cost
	changed.emit()
	return true


func hearts() -> int:
	return mini(5, juniper_memory.friendship / 20)


func befriend(amount: int) -> void:
	juniper_memory.change_friendship(amount)
	changed.emit()


## Record something that really happened, for Juniper. It goes to the scripted
## lines (by kind) and to the AI module's fact list (by text) at the same time.
func remember(text: String, kind: String, extra: Dictionary = {}) -> void:
	var e := {"day": day, "text": text, "kind": kind}
	e.merge(extra)
	var entries: Array = npc["log"]
	entries.push_front(e)
	if entries.size() > 30:
		entries.resize(30)
	juniper_memory.add_fact(day, text)
	changed.emit()


func remembered(kind: String, on_day: int) -> bool:
	for e in npc["log"]:
		if e["kind"] == kind and int(e["day"]) == on_day:
			return true
	return false


# ---------- any villager (Juniper or the cast) ----------

func memory_of(id: String) -> VillagerMemory:
	return juniper_memory if id == "juniper" else folk_memory[id]


func state_of(id: String) -> Dictionary:
	return npc if id == "juniper" else folk[id]


func hearts_of(id: String) -> int:
	return mini(5, memory_of(id).friendship / 20)


func befriend_id(id: String, amount: int) -> void:
	memory_of(id).change_friendship(amount)
	changed.emit()


## Same as remember(), for any villager.
func remember_for(id: String, text: String, kind: String, extra: Dictionary = {}) -> void:
	if id == "juniper":
		remember(text, kind, extra)
		return
	var e := {"day": day, "text": text, "kind": kind}
	e.merge(extra)
	var entries: Array = folk[id]["log"]
	entries.push_front(e)
	if entries.size() > 30:
		entries.resize(30)
	folk_memory[id].add_fact(day, text)
	changed.emit()


## Name and sell price of anything that can go in the shipping bin (crops and GOODS).
func item_name(k: String) -> String:
	if Fishing.FISH.has(k):
		return Fishing.FISH[k]["name"]
	return CROPS[k]["name"] if CROPS.has(k) else GOODS[k]["name"]


## How a gift reads in memories and gossip: "a radish", "a bundle of firewood".
func gift_noun(k: String) -> String:
	if Fishing.FISH.has(k):
		return "a " + String(Fishing.FISH[k]["name"]).to_lower()
	return String(GOODS[k].get("gift", "some " + k)) if GOODS.has(k) else "a " + k


## How many of an item you carry. Fish live in their own bag (Game.fishing), everything else in inv.
func count(k: String) -> int:
	if Fishing.FISH.has(k):
		return int(fishing["bag"].get(k, 0))
	return int(inv.get(k, 0))


## Take one of an item out of your bag (a gift). Works for crops, wood and fish.
func take_one(k: String) -> void:
	if Fishing.FISH.has(k):
		var n := int(fishing["bag"].get(k, 0)) - 1
		if n > 0:
			fishing["bag"][k] = n
		else:
			fishing["bag"].erase(k)
	else:
		inv[k] = maxi(0, int(inv.get(k, 0)) - 1)


## What you could give a villager whose gift table is `gifts`: anything listed there that you carry,
## plus every fish in your bag if they have a "fish" entry (one reaction for all fish).
func giftable(gifts: Dictionary) -> Array:
	var out := []
	for k in gifts:
		if k != "fish" and count(k) > 0:
			out.append(k)
	if gifts.has("fish"):
		for k in fishing["bag"]:
			if count(k) > 0:
				out.append(k)
	return out


func sell_price(k: String) -> int:
	var base: int = int(CROPS[k]["sell"]) if CROPS.has(k) else int(GOODS[k]["sell"])
	return int(round(base * FarmingSkill.price_mult(k)))


## "sunny", "rainy", or "snowy" (rain in winter is snow). Used by the AI context and the story.
func weather_word() -> String:
	if not rain:
		return "sunny"
	return "snowy" if season() == "winter" else "rainy"


func crop_ready(f: Dictionary) -> bool:
	return f["crop"] != "" and int(f["age"]) >= int(CROPS[f["crop"]]["days"])


# ---------- shop ----------

func buy_seeds(crop: String, qty: int) -> bool:
	var cost: int = SpeechSkill.price(CROPS[crop]["seed"] * qty)
	if gold < cost or (crop == "pumpkin" and not shop_pumpkin) or not in_season(crop):
		return false
	gold -= cost
	SpeechSkill.on_buy()
	inv[crop + "_seed"] += qty
	rebuild_slots()
	changed.emit()
	return true


func buy_big_can() -> bool:
	var extra := int(skills["applied"]["max_water"]) + Smithing.water_bonus()  # perk and can-upgrade bonuses stay on top of the big can
	var cost: int = SpeechSkill.price(250)
	if gold < cost or max_water >= 40 + extra:
		return false
	gold -= cost
	SpeechSkill.on_buy()
	max_water = 40 + extra
	water = max_water
	changed.emit()
	return true


# ---------- end of day ----------

func end_day(passed_out: bool) -> void:
	var sold: Array[String] = []
	var earn := 0
	var shipped := 0
	var wood_shipped := 0
	var sold_counts := {}
	for k in bin:
		var q: int = bin[k]
		if q > 0:
			sold_counts[k] = q
			sold.append("%d %s" % [q, item_name(k).to_lower()])
			earn += q * sell_price(k)
			if CROPS.has(k):
				shipped += q  # "crops shipped" (stats, the big-ship gossip) counts crops only
			else:
				wood_shipped += q if k == "wood" else 0
			bin[k] = 0
	var fish_pay := Fishing.payout(fishing, sold)
	earn += int(fish_pay[0])  # fish don't count toward "crops shipped"
	earn += SpeechSkill.sell_bonus(earn)  # speech tree: Market Charm, a % of the whole night's pay
	gold += earn
	stats["earned"] += earn
	stats["shipped"] += shipped
	FarmingSkill.on_ship(shipped)
	if shipped >= 6:
		remember("You saw %s's shipping bin overflowing with %d crops." % [PLAYER_NAME, shipped], "bigship")
		remember_for("wren", "On your mail round you saw %s's shipping bin overflowing with %d crops." % [PLAYER_NAME, shipped], "bigship")
		Gossip.start("wren", "%s's shipping bin was overflowing with crops" % PLAYER_NAME, "your shipping bin was overflowing")
	var lost := 0
	if passed_out:
		lost = mini(int(gold * 0.1), 100)
		gold -= lost
		remember("You heard %s passed out in the field past 2 AM." % PLAYER_NAME, "passout")
		remember_for("bram", "You found %s asleep in the field past 2 AM and carried them home." % PLAYER_NAME, "passout")
		Gossip.start("bram", "Bram found %s asleep in the field at 2 AM and carried them home" % PLAYER_NAME, "Bram had to carry you home from the field at 2 AM")

	var grew := 0
	var dry := 0
	var ready := 0
	for k in field:
		var f: Dictionary = field[k]
		if f["crop"] != "":
			var need: int = CROPS[f["crop"]]["days"]
			if int(f["age"]) < need:
				if f["water"] or FarmingSkill.dew():  # Morning Dew perk: unwatered may grow
					f["age"] = mini(need, int(f["age"]) + (FarmingSkill.growth() if f["water"] else 1))
					grew += 1
				else:
					dry += 1
			if int(f["age"]) >= need:
				ready += 1
		f["water"] = false
	var regrown := Wood.overnight()
	Mine.overnight()  # cave rocks come back every morning

	Gossip.spread_day()
	var ended := day
	day += 1
	SpeechSkill.on_new_day()
	minute = 6 * 60
	_clock = 0.0
	energy = int(max_energy * 0.6) if passed_out else max_energy
	if not passed_out:
		energy += ExplorationSkill.morning_energy()  # Wayfarer perk: wake with extra energy
	var new_season := season_of(day) != season_of(ended)
	var withered := 0
	if new_season:
		withered = wither_out_of_season()
		ready = 0
		for k in field:
			if crop_ready(field[k]):
				ready += 1
	rain = day > 2 and randf() < 0.22
	if rain:
		for k in field:
			field[k]["water"] = true
	Gossip.start_happenings()
	if ended >= DAYS and not endless:
		over = true
	rebuild_slots()
	Hooks.overnight()  # feature systems (hooks.gd)
	save_game()
	changed.emit()
	for k in sold_counts:
		notify("shipped", {"item": k, "n": sold_counts[k]})
	notify("day_started", {"day": day, "season": season()})
	day_ended.emit({"ended": ended, "passed_out": passed_out, "lost": lost, "earn": earn, "sold": sold,
		"grew": grew, "dry": dry, "ready": ready, "over": over, "regrown": regrown, "wood_shipped": wood_shipped,
		"new_season": season() if new_season else "", "withered": withered})


## New season: every crop that doesn't grow in it dies, ripe or not, and leaves a
## withered plant on the tile (the hoe clears it). Returns how many died.
func wither_out_of_season() -> int:
	if FarmingSkill.evergreen():  # farming capstone perk
		return 0
	var n := 0
	for k in field:
		var f: Dictionary = field[k]
		if f["crop"] != "" and not in_season(f["crop"]):
			f["crop"] = ""
			f["age"] = 0
			f["dead"] = true
			n += 1
	return n


# ---------- saving ----------

## Fire a game event for feature systems (quests, bounties...). Names: Hooks.EVENTS.
func notify(name: String, data: Dictionary = {}) -> void:
	event.emit(name, data)
	Hooks.on_event(name, data)


func save_game() -> void:
	var d := {"v": SAVE_VERSION, "day": day, "minute": minute, "gold": gold, "energy": energy, "max_energy": max_energy,
		"water": water, "max_water": max_water, "sel": sel, "inv": inv, "bin": bin, "field": field, "trees": trees, "rain": rain,
		"shop_pumpkin": shop_pumpkin, "over": over, "endless": endless, "stats": stats, "npc": npc,
		"juniper_memory": juniper_memory.to_dict(), "folk": folk, "rumors": rumors, "rumor_seq": rumor_seq, "told": told,
		"folk_memory": _folk_memory_dict(), "fishing": fishing, "skills": skills, "mine": mine, "ext": ext}
	var story = get_node_or_null("/root/Story")
	if story:
		d["story"] = story.to_dict()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY or int(d.get("v", 0)) != SAVE_VERSION:
		return false
	new_game()
	day = int(d["day"])
	minute = int(d["minute"])
	gold = int(d["gold"])
	energy = int(d["energy"])
	max_energy = int(d["max_energy"])
	water = int(d["water"])
	max_water = int(d["max_water"])
	sel = int(d["sel"])
	for k in inv:
		inv[k] = int(d["inv"].get(k, 0))
	for k in bin:
		bin[k] = int(d["bin"].get(k, 0))
	for k in d["field"]:
		var f: Dictionary = d["field"][k]
		field[k] = {"water": bool(f["water"]), "crop": String(f["crop"]), "age": int(f["age"])}
		if f.get("dead", false):
			field[k]["dead"] = true
	for k in d.get("trees", {}):
		var t: Dictionary = d["trees"][k]
		trees[k] = {"stump": int(t["stump"])} if t.has("stump") else {"hits": int(t.get("hits", 0))}
	rain = bool(d["rain"])
	shop_pumpkin = bool(d["shop_pumpkin"])
	over = bool(d["over"])
	endless = bool(d["endless"])
	stats = {"shipped": int(d["stats"]["shipped"]), "earned": int(d["stats"]["earned"]), "felled": int(d["stats"].get("felled", 0))}
	var n: Dictionary = d["npc"]
	npc = {"met": bool(n["met"]), "talked_day": int(n["talked_day"]), "gift_day": int(n["gift_day"]),
		"quest": String(n["quest"]), "seed_gift": bool(n["seed_gift"]), "chat_idx": int(n["chat_idx"]), "log": []}
	for e in n["log"]:
		var copy: Dictionary = e.duplicate()
		copy["day"] = int(copy["day"])
		npc["log"].append(copy)
	juniper_memory = VillagerMemory.from_dict(d["juniper_memory"])
	_load_folk(d)
	fishing = Fishing.state_from(d.get("fishing"))
	mine = Mine.state_from(d.get("mine"))
	skills = Skills.state_from(d.get("skills"))
	var e = d.get("ext", {})
	ext = e.duplicate(true) if typeof(e) == TYPE_DICTIONARY else {}
	Skills.apply_stats()
	var story = get_node_or_null("/root/Story")
	if story:
		story.from_dict(d.get("story", {}))
	rebuild_slots()
	changed.emit()
	return true


func _folk_memory_dict() -> Dictionary:
	var out := {}
	for id in folk_memory:
		out[id] = folk_memory[id].to_dict()
	return out


## Older saves (before the extra villagers) simply start them fresh.
func _load_folk(d: Dictionary) -> void:
	var fs: Dictionary = d.get("folk", {})
	var fm: Dictionary = d.get("folk_memory", {})
	for id in Cast.ids():
		if fs.has(id):
			var n: Dictionary = fs[id]
			folk[id] = {"met": bool(n["met"]), "talked_day": int(n["talked_day"]), "gift_day": int(n["gift_day"]),
				"chat_idx": int(n["chat_idx"]), "log": []}
			for e in n["log"]:
				var copy: Dictionary = e.duplicate()
				copy["day"] = int(copy["day"])
				folk[id]["log"].append(copy)
		if fm.has(id):
			folk_memory[id] = VillagerMemory.from_dict(fm[id])
	for r in d.get("rumors", []):
		rumors.append({"id": int(r["id"]), "day": int(r["day"]), "source": String(r["source"]), "news": String(r["news"]),
			"news_you": String(r["news_you"]), "heard": (r["heard"] as Dictionary).duplicate()})
	rumor_seq = int(d.get("rumor_seq", 0))
	var t: Dictionary = d.get("told", {})
	for id in t:
		told[id] = []
		for x in t[id]:
			told[id].append(int(x))


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
