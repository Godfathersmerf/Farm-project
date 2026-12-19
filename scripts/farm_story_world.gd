## Connects the story director (res://addons/story_director) to this farm game.
## The director reads facts through snapshot() and asks for changes through
## apply_effects(). It never edits Game directly.
class_name FarmStoryWorld
extends StoryWorld


func snapshot() -> Dictionary:
	var s := {
		"day": Game.day,
		"season": Game.season(),  # "spring", "summer", "fall", "winter"
		"season_day": Game.day_of_season(),
		"days_left": Game.DAYS - Game.day,
		"minute": Game.minute,
		"gold": Game.gold,
		"energy": Game.energy,
		"rain": Game.rain,
		"weather": Game.weather_word(),  # "sunny", "rainy", "snowy"
		"felled": int(Game.stats.get("felled", 0)),
		"fish_caught": Fishing.caught_total(Game.fishing),
		"friendship": Game.juniper_memory.friendship,  # Juniper
		"hearts": Game.hearts(),
		"met": Game.npc["met"],  # met Juniper
		"quest": Game.npc["quest"],
		"seed_gift": Game.npc["seed_gift"],
		"shop_pumpkin": Game.shop_pumpkin,
		"big_can": Game.max_water >= 40,
		"shipped": Game.stats["shipped"],
		"earned": Game.stats["earned"],
		"passed_out_yesterday": _anyone_remembers("passout", Game.day - 1),
		"big_ship_yesterday": _anyone_remembers("bigship", Game.day - 1),
	}
	# Every villager: "friendship.mira", "met.bram", ... (Juniper too, as "friendship.juniper").
	for id in Cast.everyone():
		s["friendship." + id] = Game.memory_of(id).friendship
		s["met." + id] = Game.state_of(id)["met"]
	for k in Game.inv:
		s["inv." + k] = Game.inv[k]
	var tiles := 0
	var planted := 0
	var ready := 0
	for k in Game.field:
		var f: Dictionary = Game.field[k]
		tiles += 1
		if f["crop"] != "":
			planted += 1
			if Game.crop_ready(f):
				ready += 1
	s["field.tiles"] = tiles
	s["field.planted"] = planted
	s["field.ready"] = ready
	for extra in Hooks.call_all("story_facts"):  # feature systems (e.g. quests: "quest.cook" = chapters done)
		s.merge(extra, true)
	return s


func _anyone_remembers(kind: String, on_day: int) -> bool:
	for id in Cast.everyone():
		for e in Game.state_of(id)["log"]:
			if e["kind"] == kind and int(e["day"]) == on_day:
				return true
	return false


func recent_history() -> PackedStringArray:
	var out: PackedStringArray = []
	var friends: PackedStringArray = []
	for id in Cast.everyone():
		friends.append("%s: %s" % [Cast.display_name(id), Game.memory_of(id).friendship_label()])
	out.append("So far %s has shipped %d crops and earned %dg. Villagers see %s as: %s." % [
		Game.PLAYER_NAME, Game.stats["shipped"], Game.stats["earned"], Game.PLAYER_NAME, ", ".join(friends)])
	out.append("It is %s, day %d of %d. %s has felled %d trees and caught %d fish." % [Game.season_name(), Game.day_of_season(),
		Game.DAYS_PER_SEASON, Game.PLAYER_NAME, int(Game.stats.get("felled", 0)), Fishing.caught_total(Game.fishing)])
	# Juniper's memory log is written to her ("You met..."); retell it about her.
	for e in Game.npc["log"].slice(0, 6):
		var t: String = e["text"]
		if t.begins_with("You "):
			t = "Juniper " + t.substr(4)
		out.append("Day %d: %s" % [int(e["day"]), t])
	# What the town is talking about (gossip, newest first).
	var rumors: Array = Game.rumors.slice(maxi(0, Game.rumors.size() - 4))
	rumors.reverse()
	for r in rumors:
		out.append("Day %d, town talk: %s." % [int(r["day"]), r["news"]])
	return out


## Effects a beat or choice can have in this game:
##   gold, energy, water: numbers added (can be negative)
##   friendship: number, for Juniper.   friend: {"mira": 5, "bram": -2} for anyone
##   items: {"carrot": -2, "radish_seed": 4}
##   unlock_pumpkin: true
##   fact: sentence Juniper remembers (written to her: "You ...")
##   fact_for: {"bram": "You ..."} for anyone
##   gossip: {"source": "mira", "news": "Nessa won the festival", "news_you": "you won the festival"}
func apply_effects(e: Dictionary) -> void:
	if e.has("gold"):
		Game.gold = maxi(0, Game.gold + int(e["gold"]))
	if e.has("energy"):
		Game.energy = clampi(Game.energy + int(e["energy"]), 0, Game.max_energy)
	if e.has("water"):
		Game.water = clampi(Game.water + int(e["water"]), 0, Game.max_water)
	if e.has("friendship"):
		Game.befriend(int(e["friendship"]))
	for id in e.get("friend", {}):
		if Cast.everyone().has(id):
			Game.befriend_id(id, int(e["friend"][id]))
	for k in e.get("items", {}):
		if Game.inv.has(k):
			Game.inv[k] = maxi(0, Game.inv[k] + int(e["items"][k]))
		elif Fishing.FISH.has(k):  # fish live in their own bag
			Game.fishing["bag"][k] = maxi(0, int(Game.fishing["bag"].get(k, 0)) + int(e["items"][k]))
			if Game.fishing["bag"][k] == 0:
				Game.fishing["bag"].erase(k)
	if e.get("unlock_pumpkin", false):
		Game.shop_pumpkin = true
	if e.has("fact"):
		Game.remember(_fill(e["fact"]), "story")
	for id in e.get("fact_for", {}):
		if Cast.everyone().has(id):
			Game.remember_for(id, _fill(e["fact_for"][id]), "story")
	var g: Dictionary = e.get("gossip", {})
	if g.has("news") and Cast.everyone().has(String(g.get("source", ""))):
		Gossip.start(String(g["source"]), _fill(g["news"]), _fill(g.get("news_you", "")))
	Game.changed.emit()


func player_name() -> String:
	return Game.PLAYER_NAME


func _fill(t) -> String:
	return String(t).replace("{player}", Game.PLAYER_NAME)
