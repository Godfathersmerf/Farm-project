## Gossip: villagers pass news to each other, and the news becomes part of what
## they remember. All of it is game code; the AI only reads the results.
##
## A rumor is something that really happened (a gift, a finished quest, a town
## happening). It starts with one villager (its source). When two villagers are at
## the same spot at the same time (see Cast schedules), each passes the other up to
## MAX_PER_MEETING recent rumors they haven't heard yet. Hearing a rumor adds a fact
## to the listener's memory ("Mira told you: ..."), so both their scripted lines
## and the AI can bring it up, and the memory panel (M) shows it.
class_name Gossip
extends RefCounted

const MAX_PER_MEETING := 2
const MAX_AGE_DAYS := 5     # older news is stale and stops spreading
const MENTION_DAYS := 4     # villagers only bring up news this recent
const DAY_START := 6 * 60
const DAY_END := 21 * 60

const JUNIPER_HEARSAY_YOU := "%s mentioned %s. This town can't keep a secret, can it?"
const JUNIPER_HEARSAY_OTHER := "Did you hear? %s. Small towns, huh?"


## Start a rumor. news = third person ("Nessa gave Mira a carrot"), no full stop.
## news_you = the same thing said to the player ("you gave Mira a carrot"), or "" if
## it isn't about the player. Returns the rumor's id.
static func start(source: String, news: String, news_you := "") -> int:
	Game.rumor_seq += 1
	var r := {"id": Game.rumor_seq, "day": Game.day, "source": source, "news": news,
		"news_you": news_you, "heard": {source: ""}}
	Game.rumors.append(r)
	while Game.rumors.size() > 60:
		Game.rumors.pop_front()
	return r["id"]


static func knows(id: String, r: Dictionary) -> bool:
	return r["heard"].has(id)


## a tells b what a knows and b doesn't (newest first). Returns how many passed on.
static func exchange(a: String, b: String) -> int:
	var n := 0
	for i in range(Game.rumors.size() - 1, -1, -1):
		var r: Dictionary = Game.rumors[i]
		if Game.day - int(r["day"]) > MAX_AGE_DAYS:
			break
		if knows(a, r) and not knows(b, r):
			_learn(b, r, a)
			n += 1
			if n >= MAX_PER_MEETING:
				break
	return n


static func _learn(listener: String, r: Dictionary, teller: String) -> void:
	r["heard"][listener] = teller
	SpeechSkill.heard_about_you(listener, r)
	Game.remember_for(listener, "%s told you: %s." % [Cast.display_name(teller), r["news"]], "heard", {"rumor": r["id"]})


## Pairs of villagers at the same spot at this minute.
static func pairs_at(minute: int) -> Array:
	var out := []
	var all := Cast.everyone()
	for i in all.size():
		for j in range(i + 1, all.size()):
			if Cast.spot_at(all[i], minute) == Cast.spot_at(all[j], minute):
				out.append([all[i], all[j]])
	return out


## Everyone who is together right now trades news both ways.
static func spread_now(minute: int) -> int:
	var n := 0
	for p in pairs_at(minute):
		n += exchange(p[0], p[1])
		n += exchange(p[1], p[0])
	return n


## End of day: every meeting the schedules say happened today, in time order.
## (News started late in the day still spreads to whoever was there.)
static func spread_day() -> int:
	var n := 0
	for m in range(DAY_START, DAY_END, 60):
		n += spread_now(m)
	return n


## A scripted line about the newest unmentioned news this villager heard, or "".
static func hearsay_line(id: String, you_template: String, other_template: String) -> String:
	var told: Array = Game.told.get(id, [])
	for i in range(Game.rumors.size() - 1, -1, -1):
		var r: Dictionary = Game.rumors[i]
		if Game.day - int(r["day"]) > MENTION_DAYS:
			break
		if not knows(id, r) or r["source"] == id or told.has(r["id"]):
			continue
		_mark_told(id, r["id"])
		var teller := Cast.display_name(r["heard"][id])
		if r["news_you"] != "":
			return you_template % [teller, r["news_you"]]
		return other_template % [r["news"]]
	return ""


## A happening that started with this villager today, said in their own words, or "".
static func own_news_line(id: String) -> String:
	for h in Cast.HAPPENINGS:
		if int(h["day"]) == Game.day and h["who"] == id:
			var key := -1000 - Game.day  # "told" marker for a happening
			var told: Array = Game.told.get(id, [])
			if told.has(key):
				return ""
			_mark_told(id, key)
			return h["line"]
	return ""


## Called each morning: today's happenings become rumors and facts for their villager.
static func start_happenings() -> void:
	for h in Cast.HAPPENINGS:
		if int(h["day"]) == Game.day:
			Game.remember_for(h["who"], h["fact"], "happening")
			start(h["who"], h["news"])


static func _mark_told(id: String, rumor_id: int) -> void:
	if not Game.told.has(id):
		Game.told[id] = []
	Game.told[id].append(rumor_id)
	if Game.told[id].size() > 40:
		Game.told[id].pop_front()
