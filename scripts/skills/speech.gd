## Speech tree: perks (data) and the usage hooks that level Speech.
##
## Speech rises by being sociable: saying hello, chatting, typing to AI villagers, giving
## gifts (more for ones they love), finishing villager quests, and haggling at the stall.
## Every effect is game code. The AI only gets a short "how this villager feels about you"
## note, so the game plays the same with the model off.
##
## Hot spots call one-liners from here (see the speech MERGE.md):
##   SpeechSkill.on_talk(id) / on_chat(id) / on_typed(id) / on_gift(id, loved) / on_quest(id) / on_buy()
##   SpeechSkill.talk_friend(base) / gift_friend(base) / price(gold) / sell_bonus(earn) / quest_gold(gold)
##   SpeechSkill.can_gift(state) / note_gift(state) / gift_label(item, gifts) / chat_tier(hearts)
##   SpeechSkill.heard_about_you(listener, rumor) / on_new_day() / ai_ctx(id)
class_name SpeechSkill
extends RefCounted

const HINT := "Rises when you greet, chat with and gift villagers, finish their favors, and haggle at the stall."

## Use-XP per social action (spec budget: ordinary 1-5, big moments 10-25).
## Chat and typed lines are capped per villager per day so spamming can't farm levels.
const XP := {
	"talk": 5,        # first hello of the day, per villager
	"chat": 2,        # "Chat", up to CHAT_CAP times per villager per day
	"typed": 1,       # typing to an AI villager, up to TYPED_CAP per villager per day
	"gift": 4,        # any gift
	"gift_loved": 8,  # a gift they love
	"quest": 25,      # a villager's favor handed in
	"buy": 1,         # a purchase at the stall
}
const CHAT_CAP := 3
const TYPED_CAP := 5

## Grid: col 0 = friendship, col 1 = reading people, col 2 = trade.
const PERKS := {
	# Row 0: starters
	"speech_warm_greeting": {
		"name": "Warm Greeting", "desc": "Your first hello each day gives +2 friendship per rank.",
		"row": 0, "col": 0, "ranks": 2, "cost": 1, "min_level": 1,
		"effects": {"speech_talk_friend": 2},
	},
	"speech_gift_sense": {
		"name": "Gift Sense", "desc": "The gift menu shows what each villager loves and likes.",
		"row": 0, "col": 1, "cost": 1, "min_level": 1,
		"effects": {"speech_gift_sense": 1},
	},
	"speech_haggler": {
		"name": "Haggler", "desc": "Stall prices are 10% lower per rank.",
		"row": 0, "col": 2, "ranks": 2, "cost": 1, "min_level": 1,
		"effects": {"speech_haggle": 0.1},
	},
	# Row 1
	"speech_thoughtful": {
		"name": "Thoughtful Giver", "desc": "Gifts give 25% more friendship per rank.",
		"row": 1, "col": 0, "ranks": 2, "cost": 2, "min_level": 4, "requires": ["speech_warm_greeting"],
		"effects": {"speech_gift_friend": 0.25},
	},
	"speech_confidant": {
		"name": "Confidant", "desc": "Villagers open up sooner: warmer small talk, and AI villagers share their secret 20 friendship earlier.",
		"row": 1, "col": 1, "cost": 2, "min_level": 4, "requires": ["speech_gift_sense"],
		"effects": {"speech_confidant": 1},
	},
	"speech_market_charm": {
		"name": "Market Charm", "desc": "Everything you ship sells for 5% more per rank.",
		"row": 1, "col": 2, "ranks": 2, "cost": 2, "min_level": 4, "requires": ["speech_haggler"],
		"effects": {"speech_sell": 0.05},
	},
	# Row 2
	"speech_good_word": {
		"name": "Good Word", "desc": "When a villager hears gossip about you, they like you a bit more (+2).",
		"row": 2, "col": 0, "cost": 2, "min_level": 8, "requires": ["speech_thoughtful"],
		"effects": {"speech_good_word": 2},
	},
	"speech_generous": {
		"name": "Generous Heart", "desc": "Give each villager two gifts a day.",
		"row": 2, "col": 1, "cost": 2, "min_level": 8, "requires": ["speech_thoughtful", "speech_confidant"], "requires_any": true,
		"effects": {"speech_gifts_per_day": 1},
	},
	"speech_deal_maker": {
		"name": "Deal Maker", "desc": "Villager favors pay 50% more gold.",
		"row": 2, "col": 2, "cost": 2, "min_level": 8, "requires": ["speech_market_charm"],
		"effects": {"speech_quest_gold": 0.5},
	},
	# Row 3: capstone
	"speech_beloved": {
		"name": "Beloved", "desc": "Every villager gains +1 friendship each morning, and AI villagers find you charming.",
		"row": 3, "col": 1, "cost": 3, "min_level": 12, "requires": ["speech_good_word", "speech_generous"], "requires_any": true,
		"effects": {"speech_beloved": 1},
	},
}


static func _b(stat: String) -> float:
	return Skills.bonus(stat)


# ---------- usage hooks (call when the thing really happened) ----------

## Per-villager, per-day counters for the XP caps, saved in Skills.data("speech").
static func _count(key: String) -> int:
	if not Skills.ready():
		return 0
	var d := Skills.data("speech")
	if int(d.get("day", -1)) != Game.day:
		d.clear()
		d["day"] = Game.day
	d[key] = int(d.get(key, 0)) + 1
	return int(d[key])


static func on_talk(id: String) -> void:
	Skills.add_xp("speech", XP["talk"], "greet " + id)


static func on_chat(id: String) -> void:
	if _count("chat:" + id) <= CHAT_CAP:
		Skills.add_xp("speech", XP["chat"], "chat " + id)


static func on_typed(id: String) -> void:
	if _count("typed:" + id) <= TYPED_CAP:
		Skills.add_xp("speech", XP["typed"], "talk " + id)


static func on_gift(id: String, loved: bool) -> void:
	Skills.add_xp("speech", XP["gift_loved"] if loved else XP["gift"], "gift " + id)


static func on_quest(id: String) -> void:
	Skills.add_xp("speech", XP["quest"], "favor " + id)


static func on_buy() -> void:
	Skills.add_xp("speech", XP["buy"], "buy")


# ---------- perk effects ----------

## Friendship from the first hello of the day.
static func talk_friend(base: int) -> int:
	return base + int(_b("speech_talk_friend"))


## Friendship from a gift. Only boosts positive amounts.
static func gift_friend(base: int) -> int:
	var m := _b("speech_gift_friend")
	if base > 0 and m > 0.0:
		return int(ceil(base * (1.0 + m)))
	return base


## What a stall price costs after haggling (never below half).
static func price(gold: int) -> int:
	return int(round(gold * maxf(0.5, 1.0 - _b("speech_haggle"))))


## Extra gold on top of the night's shipping earnings.
static func sell_bonus(earn: int) -> int:
	return int(round(earn * _b("speech_sell")))


## Gold a villager favor pays.
static func quest_gold(gold: int) -> int:
	return int(round(gold * (1.0 + _b("speech_quest_gold"))))


static func gifts_per_day() -> int:
	return 1 + int(_b("speech_gifts_per_day"))


## Can the player still give this villager a gift today? state = Game.npc or Game.folk[id].
static func can_gift(state: Dictionary) -> bool:
	if int(state.get("gift_day", -1)) != Game.day:
		return true
	return int(state.get("gifts_today", 1)) < gifts_per_day()


## Record a gift for can_gift(). Replaces `state["gift_day"] = Game.day`.
static func note_gift(state: Dictionary) -> void:
	var n := int(state.get("gifts_today", 0)) if int(state.get("gift_day", -1)) == Game.day else 0
	state["gift_day"] = Game.day
	state["gifts_today"] = n + 1


## Gift menu label; with Gift Sense it says how much they'd like it.
## gifts = the villager's gift table (item -> {friend, label, line}).
static func gift_label(item: String, gifts: Dictionary) -> String:
	var text := "%s (%d)" % [Game.item_name(item), Game.count(item)]
	if _b("speech_gift_sense") <= 0.0:
		return text
	var g: Dictionary = gifts.get(item, gifts.get("fish", {}) if Fishing.FISH.has(item) else {})
	match String(g.get("label", "")):
		"loved it":
			return text + "  - loves!"
		"liked it":
			return text + "  - likes"
		"said a polite thanks":
			return text + "  - meh"
	return text


## Which small-talk pool (by hearts) to use. Confidant reads you as one heart closer.
static func chat_tier(hearts: int) -> int:
	return mini(hearts + (1 if _b("speech_confidant") > 0.0 else 0), 3)


## Good Word: hearing news about you warms a villager. Called when a rumor is learned.
static func heard_about_you(listener: String, rumor: Dictionary) -> void:
	var n := int(_b("speech_good_word"))
	if n > 0 and String(rumor.get("news_you", "")) != "":
		Game.befriend_id(listener, n)


## Beloved: called once each morning.
static func on_new_day() -> void:
	if _b("speech_beloved") <= 0.0:
		return
	Game.befriend(1)
	for id in Game.folk:
		Game.befriend_id(id, 1)


## Extra context for the AI villager prompt: how the villager feels, never what happens.
## Merged into the ctx passed to VillagerBrain.say(); villager_brain.gd reads
## "player_notes" and "secret_bonus".
static func ai_ctx(_id: String) -> Dictionary:
	var notes: PackedStringArray = []
	if _b("speech_beloved") > 0.0:
		notes.append("You find %s easy to talk to and genuinely charming; you light up when they come by." % Game.PLAYER_NAME)
	elif _b("speech_good_word") > 0.0:
		notes.append("Around town, people speak well of %s." % Game.PLAYER_NAME)
	if _b("speech_confidant") > 0.0:
		notes.append("You trust %s and feel you can tell them personal things." % Game.PLAYER_NAME)
	var d := {}
	if not notes.is_empty():
		d["player_notes"] = " ".join(notes)
	if _b("speech_confidant") > 0.0:
		d["secret_bonus"] = 20
	return d
