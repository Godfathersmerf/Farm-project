## Scripted lines for the cast villagers (data in cast.gd). Used when the AI is off
## or fails, and as the place where game RULES happen (friendship, gifts, facts),
## exactly like juniper_lines.gd does for Juniper.
class_name FolkLines
extends RefCounted


## Greeting, from what the villager remembers, in priority order.
static func greet(id: String) -> String:
	var v: Dictionary = Cast.FOLK[id]
	var n: Dictionary = Game.folk[id]
	var y := Game.day - 1
	if not n["met"]:
		n["met"] = true
		Game.remember_for(id, "You met %s, who just took over the old farm." % Game.PLAYER_NAME, "met")
		return v["intro"]
	for e in n["log"]:
		if e["kind"] == "gift":
			if int(e["day"]) == y and e.get("love", false) and not Game.told.get(id, []).has(-2000 - Game.day):
				Game.told[id] = Game.told.get(id, []) + [-2000 - Game.day]
				return v["gift_yesterday"] % e["item"]
			break
	var own := Gossip.own_news_line(id)
	if own != "":
		return own
	var heard := Gossip.hearsay_line(id, v["hearsay_you"], v["hearsay_other"])
	if heard != "":
		return heard
	if Game.rain:
		return v.get("snow", v["rain"]) if Game.season() == "winter" else v["rain"]
	if Game.minute >= 18 * 60:
		return v["late"]
	return v["greet"][Game.day % v["greet"].size()]


## Small talk. Gets warmer as friendship grows.
static func chat(id: String) -> String:
	var n: Dictionary = Game.folk[id]
	var pool: Array = Cast.FOLK[id]["chat"][SpeechSkill.chat_tier(Game.hearts_of(id))]
	var i: int = n["chat_idx"]
	n["chat_idx"] = i + 1
	return pool[i % pool.size()]


## Crops a villager has no line for (the newer seasonal crops).
const GIFT_DEFAULT := {"friend": 6, "label": "liked it", "line": "A %s! How thoughtful. Thank you."}


## Applies the gift rule and returns the scripted reaction.
static func gift(id: String, item: String) -> String:
	var gifts: Dictionary = Cast.FOLK[id]["gifts"]
	var g: Dictionary = gifts.get(item, gifts.get("fish", GIFT_DEFAULT) if Fishing.FISH.has(item) else GIFT_DEFAULT)
	var name := Cast.display_name(id)
	SpeechSkill.note_gift(Game.folk[id])
	Game.take_one(item)
	Game.befriend_id(id, SpeechSkill.gift_friend(g["friend"]))
	SpeechSkill.on_gift(id, g["label"] == "loved it")
	var noun := Game.gift_noun(item)
	Game.remember_for(id, "%s gave you %s. You %s." % [Game.PLAYER_NAME, noun, g["label"]], "gift", {"item": item, "love": g["label"] == "loved it"})
	Gossip.start(id, "%s gave %s %s, and %s %s" % [Game.PLAYER_NAME, name, noun, name, g["label"]], "you gave %s %s" % [name, noun])
	return g["line"] % Game.item_name(item).to_lower() if g["line"].contains("%s") else g["line"]
