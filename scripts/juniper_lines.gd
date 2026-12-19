## Juniper's scripted lines: used when the AI is off, or when the model fails.
## Also owns her story beats (quest, pumpkin seeds), because those are game RULES:
## the AI may word them, but it never decides them.
class_name JuniperLines
extends RefCounted

const CHAT := [
	["The soil on your farm is good. Old Mr. Abernathy grew radishes there every spring.",
	 "Radishes are quick. Three days, as long as you water them every day.",
	 "Carrots take longer, but they sell for almost double. Just saying."],
	["I came here to be a painter. Then I started painting flowers, then growing them, and now I mostly just grow them.",
	 "Watering every morning sounds boring until you start counting on it. Then it's the best part of the day.",
	 "If you ever pass out in the field, someone will drag you home. That someone might be me. Please don't."],
	["I like that you keep stopping by. Most people only come to the stall when they need something.",
	 "My grandmother said a garden remembers who looks after it. I think people do too.",
	 "Sometimes I close the stall early and just sit by the pond. You should try it."],
	["This town felt quiet before you came. It's a good quiet now.",
	 "I saved you the best spot at the stall. Don't tell anyone.",
	 "Same time tomorrow? I'll have tea."],
]

const GIFTS := {
	"pumpkin": {"friend": 16, "label": "loved it", "line": "A pumpkin? For me? This is going right in the middle of the stall. Thank you!"},
	"carrot": {"friend": 9, "label": "liked it", "line": "Carrots! Sweet and crunchy. You've got good taste."},
	"radish": {"friend": 3, "label": "said a polite thanks", "line": "A radish! Peppery. Thank you, really."},
	"sunflower": {"friend": 16, "label": "loved it", "line": "A sunflower! I'm painting this before it goes in a vase. Thank you!"},
	"strawberry": {"friend": 9, "label": "liked it", "line": "Strawberries, still warm from the sun. You remembered I like sweet things."},
	"tomato": {"friend": 9, "label": "liked it", "line": "Ooh, a proper summer tomato. Salt and nothing else. Thank you!"},
	"melon": {"friend": 9, "label": "liked it", "line": "A melon! We're having this at the stall right now. Grab a slice."},
	"corn": {"friend": 6, "label": "liked it", "line": "Corn! I'll dry the husks and make little dolls for the stall."},
	"eggplant": {"friend": 6, "label": "liked it", "line": "Such a pretty purple. I might paint it before I cook it."},
	"kale": {"friend": 3, "label": "said a polite thanks", "line": "Kale! Brave little plant, growing in the snow. Thank you."},
	"wood": {"friend": 6, "label": "liked it", "line": "Firewood! The stall gets chilly at dusk. Thank you!"},
	"fish": {"friend": 3, "label": "said a polite thanks", "line": "A %s! Um. I'll... take it to Mira. She'll know what to do. Thank you!"},
}


## Greeting. Reads her memory in priority order.
func greet() -> String:
	var n: Dictionary = Game.npc
	var y := Game.day - 1
	if not n["met"]:
		n["met"] = true
		Game.remember("You met %s, who just took over the old farm." % Game.PLAYER_NAME, "met")
		return "Oh! You must be the one who took over the old farm. I'm Juniper, I keep the flower beds in town. If you need seeds, the stall is open from 8 to 6."
	if Game.remembered("passout", y):
		return "You look half asleep. Somebody found you snoring out in the field last night! Bed before 2, okay?"
	for e in n["log"]:
		if e["kind"] == "gift":
			if int(e["day"]) == y and e.get("love", false):
				return "I'm still smiling about that %s you gave me yesterday." % e["item"]
			break
	var own := Gossip.own_news_line("juniper")
	if own != "":
		return own
	var heard := Gossip.hearsay_line("juniper", Gossip.JUNIPER_HEARSAY_YOU, Gossip.JUNIPER_HEARSAY_OTHER)
	if heard != "":
		return heard
	var since: int = Game.day - int(n["talked_day"])
	if int(n["talked_day"]) > 0 and since >= 3:
		return "There you are! It's been %d days. I was starting to think the crows had carried you off." % since
	if Game.remembered("bigship", y):
		return "I saw your shipping bin last night. It was practically overflowing! Business is good, huh?"
	if Game.rain and Game.season() == "winter":
		return "Snow day! The kale doesn't mind one bit, and I've got cocoa going at the stall."
	if Game.rain:
		return "Rain day! Your crops get a free drink, and I get an excuse to drink tea."
	if n["quest"] == "active":
		return "Are those carrots I see in your bag?" if Game.inv["carrot"] >= 3 else "Any luck with those carrots? No rush. Well, a little rush."
	if Game.minute >= 18 * 60:
		return "Still working this late? Your farm's lucky to have you."
	return ["Morning, farmer! Or is it afternoon already?", "Hi! The bees are busy today, so I am too.", "Oh, hello again!"][Game.day % 3]


## "Chat". Returns {"text": String, "event": "" | "quest_offer" | "seeds"}.
## Story beats fire here no matter which brain writes the words.
func chat() -> Dictionary:
	var n: Dictionary = Game.npc
	if n["quest"] == "none" and Game.day >= 2:
		return {"event": "quest_offer", "text": "Actually, can I ask a favor? I want to make carrot soup for the stall, and nobody in town grows carrots. Could you bring me three?"}
	if Game.hearts() >= 2 and not n["seed_gift"]:
		n["seed_gift"] = true
		Game.inv["pumpkin_seed"] += 3
		Game.shop_pumpkin = true
		Game.remember("You gave %s three pumpkin seeds from your grandmother's patch, and asked the stall to stock them." % Game.PLAYER_NAME, "seeds")
		return {"event": "seeds", "text": "I've been saving these for someone who'd actually look after them. Pumpkin seeds, from my grandmother's patch. Take three. I told the stall to stock them too."}
	var pool: Array = CHAT[SpeechSkill.chat_tier(Game.hearts())]
	var i: int = n["chat_idx"]
	n["chat_idx"] = i + 1
	return {"event": "", "text": pool[i % pool.size()]}


## Crops with no line of their own above (the newer seasonal crops).
const GIFT_DEFAULT := {"friend": 6, "label": "liked it", "line": "Oh, a %s! Fresh from your field? Thank you!"}


## Applies the gift rule and returns the scripted reaction.
func gift(item: String) -> String:
	var g: Dictionary = GIFTS.get(item, GIFTS["fish"] if Fishing.FISH.has(item) else GIFT_DEFAULT)
	SpeechSkill.note_gift(Game.npc)
	Game.take_one(item)
	Game.befriend(SpeechSkill.gift_friend(g["friend"]))
	SpeechSkill.on_gift("juniper", g["label"] == "loved it")
	var noun := Game.gift_noun(item)
	Game.remember("%s gave you %s. You %s." % [Game.PLAYER_NAME, noun, g["label"]], "gift", {"item": item, "love": g["label"] == "loved it"})
	Gossip.start("juniper", "%s gave Juniper %s, and she %s" % [Game.PLAYER_NAME, noun, g["label"]], "you gave Juniper %s" % noun)
	return g["line"] % Game.item_name(item).to_lower() if g["line"].contains("%s") else g["line"]
