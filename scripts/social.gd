## Social: the Politician job's systems (docs/design/jobs.md, docs/design/quests/politician.md).
## All facts here are game code; the AI only ever reads them as villager facts.
##
## - Rumor tone: every rumor in Game.rumors gets a tone (good, bad, neutral) and who it's about
##   ("player" or a villager id). Kept in this system's state, keyed by rumor id, so gossip.gd's
##   rumors keep their shape. New rumors are classified by their text when we next look.
## - Approval 0-100: how the whole town sees you. Each night it drifts toward a target built from
##   friendship and the tone of the rumors each villager has heard about you (plus favors you brokered).
##   It rises by RISE of the gap a night, so it lags friendship by a lot (see APPROVAL below).
## - Working rumors (unlock rumor_view): see what's going around; spin a true recent deed of yours into
##   a rumor at a villager; pass news on; set the record straight with a villager carrying a bad rumor.
##   Pushing too hard backfires: telling the same rumor to everyone in one day, or gossiping about a friend.
## - Social web (unlock social_web): each villager has one want (WANTS); learn it by asking a friend.
## - Brokering (unlock brokering): introduce a villager who can help to one who needs it.
## - Election: run_election() -> each villager votes on friendship + the tone they've heard; majority wins.
##
## In game: G near a villager opens "a word" with them (also from inside their talk menu);
## G anywhere else shows the rumors and the town web. Nothing shows until a Politician unlock is set.
extends RefCounted

const ID := "social"
const UNLOCKS := ["rumor_view", "social_web", "brokering", "town_board", "mayor"]

## APPROVAL. Target = FRIEND_W x average friendship (0-1) + TONE_W x town tone (-1..1) + BROKER_W per
## favor brokered (max BROKER_MAX). Each night approval moves RISE of the way up to the target (FALL down).
## A talker maxes friendship by day 9 in tests/sim.gd (pacing-findings problem 6; day 6 in social_test's
## best-case talker, who gives everyone a loved gift daily) and fills every impression with good news in a
## few days, so the target is ~80 by then. At RISE 0.10 approval is ~35 after one season, passes 50 around
## day 12-14 (the talker reaches Speech 10, the election gate, on day 15) and nears 75 at the end of year one
## (day 28) without brokering, which adds up to 20 more. A player who stops visiting drifts down at FALL.
const FRIEND_W := 50.0
const TONE_W := 30.0
const BROKER_W := 5.0
const BROKER_MAX := 20.0
const RISE := 0.10
const FALL := 0.15
## How much one heard rumor moves a villager's impression; IMPRESSION_CAP heard rumors fill it.
const GOOD_W := 1.0
const BAD_W := 2.0
const IMPRESSION_CAP := 4.0
const FRESH_DAYS := 7          # older rumors count half
const BACKFIRE_HIT := 5        # approval lost at once when you push too hard
const FRIEND_HEARTS := 3       # gossiping about someone at this many hearts or more backfires
const BROKER_FRIEND := 6       # friendship with both villagers you introduce
const BROKER_APPROVAL := 2     # approval at once for a brokered favor
const ASK_HEARTS := 2          # a villager tells you what they want at this many hearts
const DEED_DAYS := 1           # deeds from today and yesterday can be spun into rumors
const VOTE_BAR := 0.55         # vote yes if 0.6 x friendship + 0.4 x tone (both 0-1) reach this
const DAYS_PER_YEAR := 28
const KEY := KEY_G

## Speech XP (speech.gd budget: ordinary 1-5, big moments 10-25).
const XP_SPIN := 3
const XP_REACH := 2   # a rumor you started reaches a new villager (counted overnight)
const XP_BLUNT := 5
const XP_BROKER := 15

## Words in a rumor about the player that make it bad news. Anything else about the player is good,
## except a gift met with a polite thanks (neutral).
const BAD_WORDS := ["asleep", "passed out", "carried them home", "carry you home", "fainted", "bragging",
	"gossiping", "same story", "rude", "argued", "broke", "lost"]
const NEUTRAL_WORDS := ["polite thanks"]

## One want per villager (data). need/offers are tags: a villager who offers what another needs can be
## introduced to them (brokering). ask = what they say when you ask; want = how the web shows it.
const WANTS := {
	"juniper": {"want": "someone handy to fix the leaky awning over her stall", "need": "repairs",
		"offers": ["flowers"], "offer_text": "cut flowers from the stall",
		"ask": "Honestly? The awning leaks on every flower I own. If anyone in this town knew a hammer from a hoe..."},
	"mira": {"want": "fresh flowers to brighten up her bread cart", "need": "flowers",
		"offers": ["bread"], "offer_text": "warm bread every morning",
		"ask": "Flowers, dear. My cart looks so plain next to Juniper's stall. A few fresh stems and it'd sing."},
	"bram": {"want": "word from his brother up the coast; his hands shake too much to write", "need": "letters",
		"offers": ["repairs"], "offer_text": "a boatwright's hands for any repair",
		"ask": "Haven't heard from my brother in two winters. Can't hold a pen steady anymore. Never mind me."},
	"wren": {"want": "a hot lunch somewhere on her long mail round", "need": "bread",
		"offers": ["letters"], "offer_text": "writing and carrying letters anywhere",
		"ask": "Lunch! I skip it every day. By the time I'm at the far end of the route my stomach's writing complaints."},
}

## Deeds you can spin into a rumor: event -> [kind, third-person template, to-you template, singular, plural].
## %s = player name, %d = count.
const DEEDS := {
	"harvested": ["harvest", "%s brought in %s in one day", "you brought in %s", "a crop", "%d crops"],
	"fish_caught": ["fish", "%s caught %s in one day", "you caught %s", "a fish", "%d fish"],
	"tree_felled": ["trees", "%s chopped %s for firewood", "you chopped %s", "a tree", "%d trees"],
	"monster_defeated": ["monsters", "%s drove off %s out past town", "you drove off %s", "a monster", "%d monsters"],
	"rock_broken": ["ore", "%s dug %s out of the rock", "you dug up %s", "some ore", "ore %d times"],
	"shipped": ["shipped", "%s sent %s to market", "you sent %s to market", "a crate of goods", "%d goods"],
	"cooked": ["cooked", "%s cooked %s", "you cooked %s", "a fine dish", "%d dishes"],
	"crafted": ["crafted", "%s made %s at the forge", "you made %s at the forge", "something", "%d things"],
	"order_done": ["orders", "%s filled %s at the forge", "you filled %s", "an order", "%d orders"],
	"bounty_done": ["bounties", "%s finished %s from the town board", "you finished %s from the board", "a job", "%d jobs"],
	"floor_cleared": ["floors", "%s cleared %s of the Old Mine", "you cleared %s of the Old Mine", "a floor", "%d floors"],
	"catered": ["catered", "%s catered %s", "you catered %s", "a town event", "%d town events"],
}

static var _main: Node = null
static var _news: Array = []   # [title, text] to show when the HUD is free (election results)


# =====================================================================
# state
# =====================================================================

static func new_state() -> Dictionary:
	return {
		"tone": {},          # str(rumor id) -> {"tone": good|bad|neutral, "about": "player" | villager id}
		"approval": 0.0,
		"shown": 0,          # last approval value fired in approval_changed
		"started": {},       # str(rumor id) -> {"day", "reach"}: rumors the player started
		"tells": {},         # str(rumor id) -> {"day", "who": [ids the player told today], "backfired"}
		"blunted": {},       # str(rumor id) -> [villagers who heard your side]
		"deeds": {},         # "day:kind" -> {"day", "kind", "n", "spun"}
		"wants_known": [],
		"brokered": [],      # ["a|b", ...] sorted pair keys
		"election_day": 0,   # a scheduled election is held the night after this day
		"next_year": 1,      # first year you may run (again)
		"elections": [],     # [{"day", "won", "yes", "of"}]
		"mayor": false,
	}


static func _g() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Game") if tree else null


## This system's saved state, with any keys an older save lacks filled in.
static func st() -> Dictionary:
	var s: Dictionary = Hooks.state(ID)
	if not s.has("_ok"):
		s.merge(new_state())
		s["_ok"] = true
	return s


static func any_unlock() -> bool:
	for u in UNLOCKS:
		if Hooks.unlocked(u):
			return true
	return false


static func year() -> int:
	return (int(_g().day) - 1) / DAYS_PER_YEAR + 1


static func _name(id: String) -> String:
	return _g().PLAYER_NAME if id == "player" else Cast.display_name(id)


static func _friend01(id: String) -> float:
	return clampf(float(_g().memory_of(id).friendship) / 100.0, 0.0, 1.0)


# =====================================================================
# rumor tone
# =====================================================================

## [tone, about] for a rumor, from what it says. Rumors with words for the player are about the player.
static func classify(r: Dictionary) -> Array:
	var you := String(r.get("news_you", ""))
	var news := String(r.get("news", "")).to_lower()
	if you == "":
		return ["neutral", String(r.get("source", ""))]
	var both := news + " " + you.to_lower()
	for w in BAD_WORDS:
		if both.contains(w):
			return ["bad", "player"]
	for w in NEUTRAL_WORDS:
		if both.contains(w):
			return ["neutral", "player"]
	return ["good", "player"]


## Give every rumor we haven't seen a tone, and forget tones of rumors that fell off Game.rumors.
static func sync() -> void:
	var s := st()
	var tone: Dictionary = s["tone"]
	var live := {}
	for r in _g().rumors:
		var k := str(int(r["id"]))
		live[k] = true
		if not tone.has(k):
			var c := classify(r)
			tone[k] = {"tone": c[0], "about": c[1]}
	for key in ["tone", "started", "tells", "blunted"]:
		var d: Dictionary = s[key]
		for k in d.keys():
			if not live.has(k):
				d.erase(k)


static func rumor(rid: int) -> Dictionary:
	for r in _g().rumors:
		if int(r["id"]) == rid:
			return r
	return {}


static func tone_of(rid: int) -> String:
	sync()
	return String(st()["tone"].get(str(rid), {}).get("tone", "neutral"))


static func about_of(rid: int) -> String:
	sync()
	return String(st()["tone"].get(str(rid), {}).get("about", ""))


## Set a rumor's tone (other systems, story beats, the debug console). about "" keeps the current one.
static func set_tone(rid: int, tone: String, about := "") -> bool:
	if not tone in ["good", "bad", "neutral"] or rumor(rid).is_empty():
		return false
	sync()
	var e: Dictionary = st()["tone"][str(rid)]
	e["tone"] = tone
	if about != "":
		e["about"] = about
	return true


## Start a rumor with a tone in one call (for other systems): returns its id.
static func start(source: String, news: String, news_you: String, tone: String, about := "player") -> int:
	var rid := Gossip.start(source, news, news_you)
	sync()
	set_tone(rid, tone, about)
	return rid


static func is_blunted(r: Dictionary, v: String) -> bool:
	var b: Array = st()["blunted"].get(str(int(r["id"])), [])
	if b.has(v):
		return true
	var teller := String(r["heard"].get(v, ""))
	return teller != "" and b.has(teller)  # heard the softened version from someone you set straight


## How one villager sees you from the rumors they've heard: -1 (bad news only) to 1.
static func impression(v: String) -> float:
	sync()
	var tones: Dictionary = st()["tone"]
	var g := _g()
	var sum := 0.0
	for r in g.rumors:
		if not r["heard"].has(v):
			continue
		var t: Dictionary = tones.get(str(int(r["id"])), {})
		if t.get("about", "") != "player":
			continue
		var w := 1.0 if int(g.day) - int(r["day"]) <= FRESH_DAYS else 0.5
		match String(t.get("tone", "neutral")):
			"good":
				sum += GOOD_W * w
			"bad":
				if not is_blunted(r, v):
					sum -= BAD_W * w
	return clampf(sum / IMPRESSION_CAP, -1.0, 1.0)


static func town_tone() -> float:
	var all := Cast.everyone()
	var sum := 0.0
	for v in all:
		sum += impression(v)
	return sum / all.size()


static func avg_friendship() -> float:
	var all := Cast.everyone()
	var sum := 0.0
	for v in all:
		sum += _friend01(v)
	return sum / all.size()


# =====================================================================
# approval
# =====================================================================

## [target, friendship part, tone part, brokering part].
static func target_parts() -> Array:
	var f := FRIEND_W * avg_friendship()
	var t := TONE_W * town_tone()
	var b := minf(BROKER_MAX, BROKER_W * st()["brokered"].size())
	return [clampf(f + t + b, 0.0, 100.0), f, t, b]


static func target() -> float:
	return target_parts()[0]


static func approval() -> int:
	return int(round(float(st()["approval"])))


static func set_approval(v: float) -> void:
	st()["approval"] = clampf(v, 0.0, 100.0)
	_fire_approval()


static func change_approval(delta: float) -> void:
	set_approval(float(st()["approval"]) + delta)


static func _fire_approval() -> void:
	var s := st()
	var a := approval()
	if a != int(s["shown"]):
		s["shown"] = a
		_g().notify("approval_changed", {"value": a})


## One night of drift toward the target.
static func drift() -> void:
	var a := float(st()["approval"])
	var t := target()
	a += (t - a) * (RISE if t > a else FALL)
	set_approval(a)


# =====================================================================
# working rumors
# =====================================================================

static func _deed_text(d: Dictionary) -> Array:
	var spec: Array = []
	for ev in DEEDS:
		if DEEDS[ev][0] == d["kind"]:
			spec = DEEDS[ev]
	var n := int(d["n"])
	var what: String = spec[3] if n == 1 else (spec[4] % n if String(spec[4]).contains("%d") else spec[4])
	return [spec[1] % [_g().PLAYER_NAME, what], spec[2] % what]


## Recent true things you did that haven't been spun yet: [{key, day, kind, n, news, news_you}].
static func recent_deeds() -> Array:
	var out := []
	var g := _g()
	var deeds: Dictionary = st()["deeds"]
	for k in deeds:
		var d: Dictionary = deeds[k]
		if bool(d["spun"]) or int(g.day) - int(d["day"]) > DEED_DAYS:
			continue
		var t := _deed_text(d)
		out.append({"key": k, "day": int(d["day"]), "kind": d["kind"], "n": int(d["n"]), "news": t[0], "news_you": t[1]})
	out.sort_custom(func(a, b): return a["day"] > b["day"])
	return out


static func _note_deed(kind: String, day: int, n: int) -> void:
	var deeds: Dictionary = st()["deeds"]
	var k := "%d:%s" % [day, kind]
	if not deeds.has(k):
		deeds[k] = {"day": day, "kind": kind, "n": 0, "spun": false}
	deeds[k]["n"] = int(deeds[k]["n"]) + n


## Spin one of your recent deeds into a rumor that starts with villager v. Returns the rumor id (-1 if not).
static func spin(v: String, deed_key: String) -> int:
	var deeds: Dictionary = st()["deeds"]
	if not deeds.has(deed_key) or bool(deeds[deed_key]["spun"]):
		return -1
	var g := _g()
	var t := _deed_text(deeds[deed_key])
	deeds[deed_key]["spun"] = true
	var rid := Gossip.start(v, t[0], t[1])
	sync()
	set_tone(rid, "good", "player")
	st()["started"][str(rid)] = {"day": int(g.day), "reach": 1}
	g.remember_for(v, "%s told you: %s." % [g.PLAYER_NAME, t[0]], "heard", {"rumor": rid})
	_mark_told(v, rid)
	Skills.add_xp("speech", XP_SPIN, "rumor " + v)
	g.notify("rumor_started", {"id": rid, "tone": "good"})
	_count_tell(v, rid)
	return rid


## Recent rumors v hasn't heard that you could pass on: yours (good news about you) and town news.
static func tellable(v: String) -> Array:
	sync()
	var out := []
	var g := _g()
	for i in range(g.rumors.size() - 1, -1, -1):
		var r: Dictionary = g.rumors[i]
		if int(g.day) - int(r["day"]) > Gossip.MAX_AGE_DAYS:
			break
		if r["heard"].has(v):
			continue
		var t: Dictionary = st()["tone"].get(str(int(r["id"])), {})
		if t.get("about", "") == "player" and t.get("tone", "") != "good":
			continue  # you don't spread bad news about yourself
		if t.get("about", "") == v:
			continue  # nobody needs telling their own news
		out.append(r)
	return out


## Would passing this rumor on be gossip about a friend?
static func about_friend(rid: int) -> bool:
	var who := about_of(rid)
	return who != "" and who != "player" and _g().hearts_of(who) >= FRIEND_HEARTS


## Will telling v this rumor push it to everyone today?
static func would_push(rid: int) -> bool:
	var t: Dictionary = st()["tells"].get(str(rid), {})
	var n: int = t.get("who", []).size() if int(t.get("day", -1)) == int(_g().day) else 0
	return n + 1 >= Cast.everyone().size()


## You tell villager v a rumor. Returns {ok, backfire, text}.
static func tell(v: String, rid: int) -> Dictionary:
	var r := rumor(rid)
	var g := _g()
	if r.is_empty() or r["heard"].has(v):
		return {"ok": false, "backfire": "", "text": "%s already knows." % _name(v)}
	r["heard"][v] = "player"
	_mark_told(v, rid)
	g.remember_for(v, "%s told you: %s." % [g.PLAYER_NAME, r["news"]], "heard", {"rumor": rid})
	if about_friend(rid):
		var who := about_of(rid)
		_backfire(v, "%s was gossiping about %s" % [g.PLAYER_NAME, _name(who)], "you were gossiping about %s" % _name(who))
		g.befriend_id(who, -10)
		g.remember_for(who, "You heard %s has been spreading talk about you." % g.PLAYER_NAME, "gossiped")
		return {"ok": true, "backfire": "friend",
			"text": "%s listens, then frowns. \"Isn't %s your friend?\" Word gets around." % [_name(v), _name(who)]}
	if about_of(rid) != "player":
		g.befriend_id(v, 1)  # people like being in the know
	if _count_tell(v, rid):
		return {"ok": true, "backfire": "push",
			"text": "%s nods slowly. \"You're the third person to tell me that today. Well, you, three times.\"" % _name(v)}
	return {"ok": true, "backfire": "", "text": "%s's eyes light up. \"Really? I'll have to tell someone.\"" % _name(v)}


## Count a tell; true if this one pushed the rumor to everyone today (backfire).
static func _count_tell(v: String, rid: int) -> bool:
	var tells: Dictionary = st()["tells"]
	var k := str(rid)
	var day := int(_g().day)
	if not tells.has(k) or int(tells[k]["day"]) != day:
		tells[k] = {"day": day, "who": [], "backfired": false}
	var t: Dictionary = tells[k]
	if not t["who"].has(v):
		t["who"].append(v)
	if t["who"].size() >= Cast.everyone().size() and not bool(t["backfired"]):
		t["backfired"] = true
		var g := _g()
		_backfire(v, "%s has been telling the whole town the same story about themselves" % g.PLAYER_NAME,
			"you've been telling everyone the same story")
		return true
	return false


## Pushing too hard: approval drops now, and the town talks about that instead (a true, bad rumor).
static func _backfire(source: String, news: String, news_you: String) -> void:
	change_approval(-BACKFIRE_HIT)
	start(source, news, news_you, "bad")


static func _mark_told(id: String, rid: int) -> void:
	var told: Dictionary = _g().told
	if not told.has(id):
		told[id] = []
	if not told[id].has(rid):
		told[id].append(rid)


## Bad rumors about you that v believes (heard and not set straight).
static func bad_carried(v: String) -> Array:
	sync()
	var out := []
	for r in _g().rumors:
		var t: Dictionary = st()["tone"].get(str(int(r["id"])), {})
		if t.get("about", "") == "player" and t.get("tone", "") == "bad" and r["heard"].has(v) and not is_blunted(r, v):
			out.append(r)
	return out


## Tell v your side of a bad rumor. Anyone who hears it from v after this hears the softened version.
static func blunt(v: String, rid: int) -> bool:
	var r := rumor(rid)
	if r.is_empty() or not r["heard"].has(v) or tone_of(rid) != "bad" or is_blunted(r, v):
		return false
	var b: Dictionary = st()["blunted"]
	var k := str(rid)
	if not b.has(k):
		b[k] = []
	b[k].append(v)
	var g := _g()
	g.remember_for(v, "%s told you their side of it: %s. It doesn't sound so bad now." % [g.PLAYER_NAME, r["news"]], "blunt")
	Skills.add_xp("speech", XP_BLUNT, "blunt " + v)
	return true


# =====================================================================
# social web and brokering
# =====================================================================

static func want_of(id: String) -> Dictionary:
	return WANTS.get(id, {})


static func wants_known() -> Array:
	return st()["wants_known"].duplicate()


static func learn_want(id: String) -> bool:
	if not WANTS.has(id) or st()["wants_known"].has(id):
		return false
	st()["wants_known"].append(id)
	var g := _g()
	g.remember_for(id, "You told %s what you really want: %s." % [g.PLAYER_NAME, WANTS[id]["want"]], "want")
	g.notify("want_learned", {"who": id})
	return true


## Can a help b, or b help a?
static func matches(a: String, b: String) -> bool:
	if a == b or not WANTS.has(a) or not WANTS.has(b):
		return false
	return WANTS[a]["offers"].has(WANTS[b]["need"]) or WANTS[b]["offers"].has(WANTS[a]["need"])


static func _pair(a: String, b: String) -> String:
	return "%s|%s" % ([a, b] if a < b else [b, a])


static func brokered(a: String, b: String) -> bool:
	return st()["brokered"].has(_pair(a, b))


## Villagers a could be introduced to now: a match, not done yet, and you know the needer's want.
static func broker_options(a: String) -> Array:
	var out := []
	var known: Array = st()["wants_known"]
	for b in Cast.everyone():
		if not matches(a, b) or brokered(a, b):
			continue
		var a_helps: bool = WANTS[a]["offers"].has(WANTS[b]["need"])
		if known.has(b if a_helps else a) or known.has(a if a_helps else b):
			out.append(b)
	return out


## Introduce a and b. Needs the brokering unlock, a match, and a known want. Fires favor_brokered.
static func broker(a: String, b: String) -> bool:
	if not Hooks.unlocked("brokering") or not broker_options(a).has(b):
		return false
	var g := _g()
	st()["brokered"].append(_pair(a, b))
	for id in [a, b]:
		g.befriend_id(id, BROKER_FRIEND)
	var helper := a if WANTS[a]["offers"].has(WANTS[b]["need"]) else b
	var needer := b if helper == a else a
	var deal := "%s's %s for %s" % [_name(helper), WANTS[helper]["offer_text"], _name(needer)]
	g.remember_for(needer, "%s introduced you to %s, who can help with what you need: %s." % [g.PLAYER_NAME, _name(helper), WANTS[needer]["want"]], "brokered")
	g.remember_for(helper, "%s introduced you to %s, who could use your help." % [g.PLAYER_NAME, _name(needer)], "brokered")
	for id in [a, b]:
		var other := b if id == a else a
		start(id, "%s got %s and %s talking (%s)" % [g.PLAYER_NAME, _name(id), _name(other), deal],
			"you got %s and %s talking" % [_name(id), _name(other)], "good")
	change_approval(BROKER_APPROVAL)
	Skills.add_xp("speech", XP_BROKER, "broker %s %s" % [a, b])
	g.notify("favor_brokered", {"a": a, "b": b})
	return true


## Hours a day the schedules put a and b at the same spot (6 AM to 9 PM).
static func closeness(a: String, b: String) -> int:
	var n := 0
	for m in range(Gossip.DAY_START, Gossip.DAY_END, 60):
		if Cast.spot_at(a, m) == Cast.spot_at(b, m):
			n += 1
	return n


## Who a is close to: shared hours (3 or more) or a favor you brokered, closest first.
static func close_to(a: String) -> Array:
	var out := []
	for b in Cast.everyone():
		if b != a and (closeness(a, b) >= 3 or brokered(a, b)):
			out.append(b)
	out.sort_custom(func(x, y): return closeness(a, x) + (20 if brokered(a, x) else 0) > closeness(a, y) + (20 if brokered(a, y) else 0))
	return out


# =====================================================================
# election
# =====================================================================

static func is_mayor() -> bool:
	return bool(st()["mayor"])


static func can_run() -> bool:
	return not is_mayor() and year() >= int(st()["next_year"])


## Each villager's vote: friendship and the tone of what they've heard about you.
static func vote_score(v: String) -> float:
	return 0.6 * _friend01(v) + 0.4 * (impression(v) + 1.0) / 2.0


static func vote_of(v: String) -> bool:
	return vote_score(v) >= VOTE_BAR


## Schedule the vote for the end of this season (next season's end if this one is nearly over).
static func call_election() -> int:
	var g := _g()
	var d := int(g.day) + int(g.days_left_in_season())
	if int(g.days_left_in_season()) < 2:
		d += int(g.DAYS_PER_SEASON)
	st()["election_day"] = d
	return d


## Hold the vote now. Majority wins. Returns {won, votes: {id: bool}, yes, of} ({} if you can't run).
static func run_election(force := false) -> Dictionary:
	if not force and not can_run():
		return {}
	sync()
	var g := _g()
	var votes := {}
	var yes := 0
	for v in Cast.everyone():
		votes[v] = vote_of(v)
		yes += 1 if votes[v] else 0
	var of := votes.size()
	var won := yes * 2 > of
	var s := st()
	s["election_day"] = 0
	s["elections"].append({"day": int(g.day), "won": won, "yes": yes, "of": of})
	if won:
		s["mayor"] = true
		for v in Cast.everyone():
			g.remember_for(v, "%s won the election, %d votes to %d. %s is the mayor now." % [g.PLAYER_NAME, yes, of - yes, g.PLAYER_NAME], "mayor")
		start("wren", "%s won the election and is the new mayor of Willowbrook" % g.PLAYER_NAME, "you won the election", "good")
		if not Hooks.unlocked("mayor"):
			Hooks.unlock("mayor")
	else:
		s["next_year"] = year() + 1
		for v in Cast.everyone():
			g.remember_for(v, "%s ran for mayor and got %d of %d votes. Maybe next year." % [g.PLAYER_NAME, yes, of], "election")
	g.notify("election", {"won": won, "votes": votes, "yes": yes, "of": of})
	return {"won": won, "votes": votes, "yes": yes, "of": of}


# =====================================================================
# hooks
# =====================================================================

static func on_event(name: String, data: Dictionary) -> void:
	var g := _g()
	if g == null:
		return
	if name == "unlocked":
		_on_unlock(String(data.get("id", "")))
		return
	if not DEEDS.has(name):
		return
	var n := 1
	var day := int(g.day)
	match name:
		"rock_broken":
			if not bool(data.get("ore", false)):
				return
		"monster_defeated":
			if bool(data.get("boss", false)):
				return  # the boss has its own rumor
		"shipped":
			n = int(data.get("n", 1))
			day -= 1  # paid out the morning after
	_note_deed(DEEDS[name][0], day, n)


static func overnight() -> void:
	var g := _g()
	sync()
	var s := st()
	# your rumors reaching new villagers give a little Speech XP
	for k in s["started"]:
		var r := rumor(int(k))
		if r.is_empty():
			continue
		var reach: int = r["heard"].size()
		var e: Dictionary = s["started"][k]
		if reach > int(e["reach"]):
			Skills.add_xp("speech", XP_REACH * (reach - int(e["reach"])), "rumor reach")
			e["reach"] = reach
	var deeds: Dictionary = s["deeds"]
	for k in deeds.keys():
		if int(g.day) - int(deeds[k]["day"]) > DEED_DAYS + 1:
			deeds.erase(k)
	drift()
	if int(s["election_day"]) > 0 and int(g.day) > int(s["election_day"]):
		var res := run_election()
		s["election_day"] = 0
		if not res.is_empty():
			_news.append(["Election day", _result_text(res)])


static func _result_text(res: Dictionary) -> String:
	var names := []
	for v in res["votes"]:
		names.append("%s %s" % [_name(v), "[color=#2e7d32]yes[/color]" if res["votes"][v] else "[color=#b3261e]no[/color]"])
	var yes: int = res["yes"]
	var no: int = int(res["of"]) - yes
	var head := ""
	if res["won"]:
		head = "Wren hands you the tally herself, grinning. You won, %d votes to %d. Mayor %s!" % [yes, no, _g().PLAYER_NAME]
	else:
		head = "Wren folds the tally away gently. %d votes to %d; not this time. You can run again next year." % [yes, no]
	return head + "\n[font_size=16]" + ", ".join(names) + "[/font_size]"


## Next queued announcement [title, text], or [] (the overlay shows it when the HUD is free).
static func pop_news() -> Array:
	return _news.pop_front() if not _news.is_empty() else []


static func _on_unlock(id: String) -> void:
	var msg := ""
	match id:
		"rumor_view":
			msg = "Press G by a villager to trade news, or G anywhere to see what's going around."
		"social_web":
			msg = "Social web: press G to see who's close to whom; ask friends what they need."
		"brokering":
			msg = "Brokering: press G by a villager to introduce them to someone who can help."
	if msg != "" and _main != null and is_instance_valid(_main):
		_main.hud.toast(msg)


# ---------- UI ----------

class Overlay extends CanvasLayer:
	var label: Label
	var main: Node
	var outer: Script  # social.gd, for its static functions
	var t := 0.0

	func _ready() -> void:
		layer = 2
		label = Label.new()
		label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		label.offset_left = -140
		label.offset_right = -12
		label.offset_top = 44
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color("#f6ecd2"))
		label.add_theme_color_override("font_outline_color", Color(0.09, 0.19, 0.13))
		label.add_theme_constant_override("outline_size", 4)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)

	func _process(delta: float) -> void:
		t -= delta
		if t > 0.0:
			return
		t = 0.5
		var S = outer
		var g = get_node_or_null("/root/Game")
		label.visible = g != null and not g.over and S.any_unlock()
		if label.visible:
			label.text = ("Mayor · " if S.is_mayor() else "") + "Approval %d" % S.approval()
		if main.hud.is_open():
			return
		var n: Array = S.pop_news()
		if not n.is_empty():
			main.hud.show_dialog({"title": n[0], "text": n[1], "center": true,
				"choices": [{"label": "OK", "esc": true, "fn": main.hud.close_dialog}]})


static func attach(main: Node) -> void:
	_main = main
	var o := Overlay.new()
	o.main = main
	o.outer = Hooks.script_of(ID)
	main.add_child(o)


## The villager the player is facing (or talking to), or "".
static func _facing(main: Node) -> String:
	var hud = main.hud
	if hud._dlg.visible and hud._portrait.visible:
		return String(hud._who)
	var c: Vector2i = main.player.facing_tile()
	var who: String = main.folk.villager_at(c)
	if who == "" and _g().npc_out() and main.world.area == "farm" and c == main.juniper.tile:
		who = "juniper"
	return who


static func input(main: Node, event: InputEvent) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY):
		return false
	var g := _g()
	if g.over or main.fishing_game.active or not any_unlock() or main._switching:
		return false
	var hud = main.hud
	if hud.skills_open() or hud.is_typing() or hud._thinking.visible:
		return false
	var who := _facing(main)
	if who != "":
		open_word(main, who)
		return true
	if hud.is_open():
		return false
	open_town(main, "rumors")
	return true


static func _close(main: Node) -> void:
	if main.folk.talking != "":
		var id: String = main.folk.talking
		if main.folk.brains.has(id):
			main.folk.brains[id].end_conversation()
		main.folk.talking = ""
	main.hud.close_dialog()


static func _tone_tag(rid: int) -> String:
	match tone_of(rid):
		"good":
			return "[color=#2e7d32]good[/color]"
		"bad":
			return "[color=#b3261e]bad[/color]"
	return "[color=#7a6a5a]news[/color]"


## "A word" with a villager: what they've heard, and what you can do.
static func open_word(main: Node, v: String, note := "") -> void:
	sync()
	var g := _g()
	var hud = main.hud
	var lines := []
	if note != "":
		lines.append(note)
	if Hooks.unlocked("rumor_view"):
		var heard := []
		for r in g.rumors:
			if r["heard"].has(v) and about_of(int(r["id"])) == "player" and int(g.day) - int(r["day"]) <= Gossip.MAX_AGE_DAYS:
				heard.append("%s: %s%s" % [_tone_tag(int(r["id"])), r["news"], " (set straight)" if is_blunted(r, v) else ""])
		if heard.is_empty():
			lines.append("%s hasn't heard anything about you lately." % _name(v))
		else:
			lines.append("%s has heard:\n[font_size=15]%s[/font_size]" % [_name(v), "\n".join(heard.slice(-5))])
	var ch := []
	if Hooks.unlocked("rumor_view"):
		var deeds := recent_deeds()
		var tl := tellable(v)
		ch.append({"label": "Tell some news", "disabled": deeds.is_empty() and tl.is_empty(), "fn": func(): _tell_menu(main, v)})
		var bad := bad_carried(v)
		if not bad.is_empty():
			ch.append({"label": "Set the record straight", "fn": func():
				blunt(v, int(bad[0]["id"]))
				open_word(main, v, "You tell %s your side of it. \"Oh! Well, that's not how I heard it.\"" % _name(v))})
	if Hooks.unlocked("social_web") and WANTS.has(v) and not st()["wants_known"].has(v):
		ch.append({"label": "Ask what they need", "fn": func():
			if g.hearts_of(v) >= ASK_HEARTS:
				learn_want(v)
				open_word(main, v, "\"%s\"" % WANTS[v]["ask"])
			else:
				open_word(main, v, "%s smiles and changes the subject. Maybe when you know each other better." % _name(v))})
	if Hooks.unlocked("brokering"):
		var opts := broker_options(v)
		if not opts.is_empty():
			ch.append({"label": "Introduce them", "fn": func(): _broker_menu(main, v, opts)})
	if v == "wren" and Hooks.unlocked("town_board") and can_run() and int(st()["election_day"]) == 0:
		ch.append({"label": "Run for mayor", "disabled": approval() < 50, "fn": func():
			var d := call_election()
			open_word(main, v, "\"Finally! I'll tell everyone. The town votes at the end of day %d. Go talk to people!\"" % d)})
	ch.append({"label": "Done", "esc": true, "fn": func(): _close(main)})
	hud.show_dialog({"npc": true, "who": v, "text": "\n".join(lines), "choices": ch})


static func _tell_menu(main: Node, v: String) -> void:
	var ch := []
	for d in recent_deeds().slice(0, 3):
		var key: String = d["key"]
		var you: String = d["news_you"]
		ch.append({"label": "Spin: " + you.left(1).to_upper() + you.substr(1), "fn": func():
			spin(v, key)
			open_word(main, v, "You mention it, casually. %s will have told half the square by supper." % _name(v))})
	for r in tellable(v).slice(0, 4):
		var rid := int(r["id"])
		var you := String(r["news_you"])
		var label := ("Mention that " + you) if about_of(rid) == "player" else "Pass on: " + String(r["news"])
		label = label.left(56)
		if would_push(rid):
			label += " (again?)"
		elif about_friend(rid):
			label += " (about a friend)"
		ch.append({"label": label, "fn": func():
			var res := tell(v, rid)
			open_word(main, v, res["text"])})
	ch.append({"label": "Never mind", "esc": true, "fn": func(): open_word(main, v)})
	main.hud.show_dialog({"npc": true, "who": v, "text": "What do you tell %s?" % _name(v), "choices": ch})


static func _broker_menu(main: Node, a: String, opts: Array) -> void:
	var ch := []
	for b in opts:
		var bb: String = b
		ch.append({"label": "Introduce %s to %s" % [_name(a), _name(bb)], "fn": func():
			broker(a, bb)
			open_word(main, a, "You get %s and %s talking. By the end, they're making plans." % [_name(a), _name(bb)])})
	ch.append({"label": "Never mind", "esc": true, "fn": func(): open_word(main, a)})
	main.hud.show_dialog({"npc": true, "who": a, "text": "Who should %s meet?" % _name(a), "choices": ch})


## The town overview: rumors going around, or the social web.
static func open_town(main: Node, page: String) -> void:
	sync()
	var g := _g()
	var p := target_parts()
	var head := "[b]Approval %d[/b] [font_size=15](heading for %d: friendship %+d, talk %+d, favors %+d)[/font_size]" % \
		[approval(), int(p[0]), int(p[1]), int(p[2]), int(p[3])]
	var lines := [head]
	if page == "rumors" and Hooks.unlocked("rumor_view"):
		var shown := 0
		for i in range(g.rumors.size() - 1, -1, -1):
			var r: Dictionary = g.rumors[i]
			if int(g.day) - int(r["day"]) > Gossip.MAX_AGE_DAYS or shown >= 7:
				break
			var who := []
			for v in Cast.everyone():
				if r["heard"].has(v):
					who.append(_name(v))
			lines.append("[font_size=15]%s %s [color=#7a6a5a](%s)[/color][/font_size]" % [_tone_tag(int(r["id"])), r["news"], ", ".join(who)])
			shown += 1
		if shown == 0:
			lines.append("Nothing's going around right now.")
	elif page == "web" and Hooks.unlocked("social_web"):
		var known: Array = st()["wants_known"]
		for v in Cast.everyone():
			var w: Dictionary = WANTS.get(v, {})
			var want := String(w.get("want", "?")) if known.has(v) else "?"
			var close := []
			for b in close_to(v):
				close.append(_name(b) + ("*" if brokered(v, b) else ""))
			lines.append("[font_size=15][b]%s[/b] %s  wants: %s  offers: %s  close to: %s[/font_size]" % [_name(v),
				"♥".repeat(g.hearts_of(v)), want, w.get("offer_text", "?"), ", ".join(close) if not close.is_empty() else "-"])
	var ch := []
	if Hooks.unlocked("rumor_view"):
		ch.append({"label": "Rumors", "fn": func(): open_town(main, "rumors")})
	if Hooks.unlocked("social_web"):
		ch.append({"label": "Town web", "fn": func(): open_town(main, "web")})
	ch.append({"label": "Close", "esc": true, "fn": main.hud.close_dialog})
	main.hud.show_dialog({"title": "Willowbrook talk", "text": "\n".join(lines), "choices": ch})


# =====================================================================
# debug console
# =====================================================================

static func debug_help() -> Array:
	return [
		["approval [n]", "show approval and its target, or set it"],
		["rumors", "rumors going around, with tone and who heard"],
		["tone <id> <good|bad|neutral>", "set a rumor's tone"],
		["wants", "each villager's want, and which you know"],
		["learnwant <id>", "learn a villager's want"],
		["broker <a> <b>", "introduce two villagers (needs brokering)"],
		["election", "hold the election now"],
		["politician <0-5>", "set the first n Politician unlocks"],
	]


static func debug_command(cmd: String, args: PackedStringArray) -> String:
	match cmd:
		"approval":
			if args.size() > 0:
				set_approval(float(args[0]))
			var p := target_parts()
			return "Approval %d (target %d: friendship %+.1f, tone %+.1f, favors %+.1f)" % [approval(), int(p[0]), p[1], p[2], p[3]]
		"rumors":
			sync()
			var out := []
			for r in _g().rumors.slice(-12):
				var rid := int(r["id"])
				out.append("#%d %s/%s day %d: %s [%s]" % [rid, tone_of(rid), about_of(rid), int(r["day"]), r["news"], ",".join(r["heard"].keys())])
			return "\n".join(out) if not out.is_empty() else "No rumors."
		"tone":
			if args.size() < 2:
				return "Usage: tone <id> <good|bad|neutral>"
			return "Rumor #%s is %s." % [args[0], args[1]] if set_tone(int(args[0]), args[1]) else "No such rumor or tone."
		"wants":
			var out := []
			for v in WANTS:
				out.append("%s%s: %s (offers %s)" % [v, " (known)" if st()["wants_known"].has(v) else "", WANTS[v]["want"], WANTS[v]["offer_text"]])
			return "\n".join(out)
		"learnwant":
			if args.is_empty() or not WANTS.has(args[0]):
				return "Usage: learnwant <%s>" % "|".join(WANTS.keys())
			learn_want(args[0])
			return "You know what %s wants." % _name(args[0])
		"broker":
			if args.size() < 2:
				return "Usage: broker <a> <b>"
			if not Hooks.unlocked("brokering"):
				return "Needs the brokering unlock (politician 3)."
			if broker(args[0], args[1]):
				return "Brokered %s and %s. Approval %d." % [args[0], args[1], approval()]
			return "Can't: they must match (see wants) and you must know the want."
		"election":
			var res := run_election(true)
			return "%s: %d of %d votes. %s" % ["Won" if res["won"] else "Lost", res["yes"], res["of"], str(res["votes"])]
		"politician":
			var n := clampi(int(args[0]) if args.size() > 0 else 5, 0, 5)
			for i in n:
				if not Hooks.unlocked(UNLOCKS[i]):
					Hooks.unlock(UNLOCKS[i])
			return "Unlocked: %s" % ", ".join(UNLOCKS.slice(0, n))
	return ""
