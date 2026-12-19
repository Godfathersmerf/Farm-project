## Bounties: the town notice board, where villagers pin up problems that need a hand (mostly a fighting one).
## Design: docs/ideas/bounties.md. Plugs in through hooks.gd (this file is Hooks.SYSTEMS["bounties"]).
##
## Rules (all game code; the AI only ever reads the facts this leaves behind):
##   - Every bounty has a who and a why, and appears because something real happened (TOWN conditions below).
##   - At most CAP open on the board, named bounties included. An empty board is fine.
##   - Anyone can take one. Progress counts from the moment it's posted; "Take" says you'll handle it
##     (an untaken bounty that YOU posted gets finished by a villager after HELPER_DAYS days).
##   - Turn in at the board, or by talking to whoever posted it. Fetch bounties hand the items over then.
##   - A villager notices a problem, then posts it after `patience` days. With the town_board unlock
##     (Politician) you can post it for them right away.
##   - Named bounties are written once: a villager drops a hint (a fact and a rumor), the bounty goes up,
##     and beating it leaves a trophy on the board, a memory and a good rumor.
##
## Saved state (Hooks.state("bounties")):
##   board: [bounty]  since: {template id: day the problem was first noticed}
##   done: {id: times done}  last: {id: day last done}  named: {id: "" | hinted | posted | done}
##   trophies: [{id, day, text}]  seen: {area: last day you entered}  forest_clear: last day you beat a forest monster
## A bounty: {id, who, title, why, kind (defeat|fetch|named), area, monster, item, need, have, taken, day, by,
##   gold, friend, skill, xp}. by = the villager who posted it, or "player".
## Events fired: bounty_posted {id, by, for}, bounty_done {id, by, for} (by = "player" or the villager who did it).
extends RefCounted

const CAP := 3
const HELPER_DAYS := 3        # a bounty you posted and nobody took gets done by a villager after this
const TALK_TURN_IN := true    # talking to the poster turns in a finished bounty
## Posting needs the Politician's town_board (chapter 4 reward). Chapter 4's own objective is to post one,
## so brokering (the chapter 3 reward) also lets you post. See the report / BUILD_PLAN contract.
const POST_UNLOCKS := ["town_board", "brokering"]
const HELPERS := ["bram", "wren", "mira", "juniper"]  # who steps in for an untaken bounty, in this order

## Town bounties: the ongoing loop. kind defeat: beat `need` monsters in `area` (monster "" = any kind).
## kind fetch: bring `need` of `item`. patience: days a villager waits before posting it themselves.
## cooldown: days after it's done before the same trouble can come back. once: only ever once.
const TOWN := {
	"crows": {"who": "juniper", "title": "Crows at the seedlings", "kind": "defeat", "area": "farm", "monster": "crow",
		"need": 4, "gold": 80, "friend": 8, "skill": "combat", "xp": 15, "patience": 1, "cooldown": 4,
		"why": "Crows have found the seedlings on the farm and they're getting bold. Chase them off before they eat the lot!"},
	"forest_slimes": {"who": "wren", "title": "Slimes on the forest path", "kind": "defeat", "area": "forest", "monster": "slime",
		"need": 3, "gold": 100, "friend": 8, "skill": "combat", "xp": 20, "patience": 1, "cooldown": 5,
		"why": "My mail route goes through Whisperwood and the slimes have taken over the path. I've been going the long way round for days."},
	"wild_floor": {"who": "bram", "title": "Floor %d has gone wild", "kind": "defeat", "area": "cave%d", "monster": "",
		"need": 5, "gold": 100, "friend": 6, "skill": "combat", "xp": 25, "patience": 1, "cooldown": 7,
		"why": "Nobody's been down to floor %d of the Old Mine in a week. Things get comfortable when nobody visits. Thin them out, would you?"},
	"fetch_wood": {"who": "mira", "title": "Dry firewood for the oven", "kind": "fetch", "item": "wood",
		"need": 5, "gold": 60, "friend": 10, "skill": "exploration", "xp": 10, "patience": 0, "cooldown": 6,
		"why": "The rain soaked my woodpile and the oven won't take wet wood. Five dry pieces would save tomorrow's bread."},
	"fetch_coin": {"who": "bram", "title": "Bram's lucky coin", "kind": "fetch", "item": "old_coin", "once": true,
		"need": 1, "gold": 90, "friend": 12, "skill": "exploration", "xp": 15, "patience": 1, "cooldown": 0,
		"why": "I dropped my lucky coin down the Old Mine when I was a boy. Any old coin from down there would do. It's not about the coin."},
}
## Problem lines for the posting menu (what the villager hasn't said out loud yet).
const NEED_LINES := {
	"crows": "Juniper keeps glaring at the crows on your fence.",
	"forest_slimes": "Wren has been taking the long way round the forest.",
	"wild_floor": "Bram worries about a mine floor nobody visits.",
	"fetch_wood": "Mira's woodpile is soaked.",
	"fetch_coin": "Bram keeps patting an empty pocket.",
}

## Named bounties: written once, found through a villager. monster: the Monsters.KINDS id to beat.
## spawn: if set, this system puts the monster there while it's hinted or posted (the Slime King spawns
## on cave5 by itself). gate is checked overnight; hint is what the villager says and remembers.
const NAMED := {
	"slime_king": {"who": "bram", "title": "Wanted: the Slime King", "monster": "king_slime", "area": "cave5",
		"gold": 400, "friend": 15, "skill": "combat", "xp": 60,
		"why": "Something big and blue sits on the bottom floor of the Old Mine. My father called it the Slime King. It's why nobody goes down there anymore.",
		"hint_fact": "You told %s the old story of the Slime King on the bottom floor of the Old Mine.",
		"hint_news": "Bram says the Slime King still lives on the bottom floor of the Old Mine",
		"done_fact": "%s beat the Slime King for the town board. You can stop worrying about the bottom floor.",
		"done_news": "%s took down the Slime King, the one from Bram's old stories",
		"done_you": "you took down the Slime King from Bram's old stories",
		"trophy": "A jar of Slime King jelly, labelled by Bram"},
	"old_gloop": {"who": "wren", "title": "Wanted: Old Gloop", "monster": "gloop", "area": "forest", "spawn": [19, 10],
		"gold": 250, "friend": 15, "skill": "combat", "xp": 40, "gate_combat": 6,
		"why": "A huge mossy slime has parked itself on the forest path north of town. It ate a parcel. A whole parcel!",
		"hint_fact": "You told %s about Old Gloop, the huge slime blocking the forest path. It ate a parcel.",
		"hint_news": "Wren says a huge slime called Old Gloop is blocking the forest path, and it ate a parcel",
		"done_fact": "%s cleared Old Gloop off the forest path. Your route is open again.",
		"done_news": "%s cleared Old Gloop off the forest path, and Wren's route is open again",
		"done_you": "you cleared Old Gloop off the forest path",
		"trophy": "Wren's half-digested parcel, pinned up as a warning"},
}

static var _main: Node = null


static func _g() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Game")


static func _story() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Story")


static func new_state() -> Dictionary:
	return {"board": [], "since": {}, "done": {}, "last": {}, "named": {}, "trophies": [], "seen": {}, "forest_clear": 0}


static func st() -> Dictionary:
	var s: Dictionary = Hooks.state("bounties")
	for k in new_state():  # older saves of this system
		if not s.has(k):
			s[k] = new_state()[k]
	return s


static func board() -> Array:
	return st()["board"]


static func find(id: String) -> Dictionary:
	for b in board():
		if b["id"] == id:
			return b
	return {}


static func open_count() -> int:
	return board().size()


static func can_post() -> bool:
	for u in POST_UNLOCKS:
		if Hooks.unlocked(u):
			return true
	return false


static func times_done(id: String) -> int:
	return int(st()["done"].get(id, 0))


static func named_status(id: String) -> String:
	return String(st()["named"].get(id, ""))


# ---------- facts: is the trouble real right now? ----------

## Seedlings: planted crops that aren't ripe yet.
static func seedlings() -> int:
	var n := 0
	var g := _g()
	for k in g.field:
		var f: Dictionary = g.field[k]
		if f["crop"] != "" and not g.crop_ready(f):
			n += 1
	return n


## The mine floor you've been to that has gone longest without a visit, if it's been a week. 0 if none.
static func wild_floor() -> int:
	var day: int = _g().day
	var best := 0
	var oldest := day
	for n in range(1, Mine.FLOORS + 1):
		var a := "cave%d" % n
		if st()["seen"].has(a):
			var last := int(st()["seen"][a])
			if day - last >= 7 and last < oldest:
				oldest = last
				best = n
	return best


## {} if the trouble behind a town bounty isn't real right now, else the details ({"floor": n} etc.).
static func problem(id: String) -> Dictionary:
	var g := _g()
	match id:
		"crows":
			var story := _story()
			if seedlings() >= 3 and not (story != null and story.flags.has("scarecrow")):
				return {"seedlings": seedlings()}
		"forest_slimes":
			if g.day - int(st()["forest_clear"]) >= 4:  # 3 whole days with nobody clearing them
				return {"since": int(st()["forest_clear"])}
		"wild_floor":
			var f := wild_floor()
			if f > 0:
				return {"floor": f}
		"fetch_wood":
			if g.rain:
				return {"rain": true}
		"fetch_coin":
			if st()["seen"].has("cave1"):
				return {"mine": true}
	return {}


## Could this town bounty go up now (trouble is real, not already up, not cooling down)?
static func postable(id: String) -> bool:
	var t: Dictionary = TOWN[id]
	if not find(id).is_empty() or problem(id).is_empty():
		return false
	if t.get("once", false) and times_done(id) > 0:
		return false
	var last = st()["last"].get(id)
	return last == null or _g().day - int(last) >= int(t["cooldown"])


## Town troubles someone has right now that aren't on the board yet (for the posting menu).
static func current_problems() -> Array:
	var out := []
	for id in TOWN:
		if postable(id):
			out.append(id)
	return out


# ---------- posting ----------

static func _make(id: String) -> Dictionary:
	var t: Dictionary = TOWN[id]
	var b := {"id": id, "who": t["who"], "title": t["title"], "why": t["why"], "kind": t["kind"],
		"area": String(t.get("area", "")), "monster": String(t.get("monster", "")), "item": String(t.get("item", "")),
		"need": int(t["need"]), "have": 0, "taken": false, "day": _g().day, "by": t["who"],
		"gold": int(t["gold"]), "friend": int(t["friend"]), "skill": t["skill"], "xp": int(t["xp"])}
	if id == "wild_floor":
		var f: int = int(problem(id).get("floor", 0))
		if f <= 0:
			f = 1
		b["title"] = String(t["title"]) % f
		b["why"] = String(t["why"]) % f
		b["area"] = "cave%d" % f
		b["gold"] = int(t["gold"]) + 20 * f
	return b


## Put a town bounty up. by: the villager posting it, or "player" (Politician posting for them).
## force: skip the checks (debug). Returns the bounty, or {} if it can't go up.
static func post(id: String, by := "", force := false) -> Dictionary:
	if not TOWN.has(id):
		return {}
	if not force and (open_count() >= CAP or not postable(id)):
		return {}
	if not find(id).is_empty():
		return find(id)
	var b := _make(id)
	if by != "":
		b["by"] = by
	board().append(b)
	st()["since"].erase(id)
	_posted(b)
	return b


## Post a villager's problem yourself (needs the unlock). Returns a line for the player.
static func player_post(id: String) -> String:
	if not can_post():
		return "Only someone the town trusts can pin up bounties. (Needs the town board.)"
	if open_count() >= CAP:
		return "The board is full. Finish something first."
	var b := post(id, "player")
	if b.is_empty():
		return "That trouble isn't real right now."
	var g := _g()
	var who: String = b["who"]
	g.remember_for(who, "%s pinned up a bounty on the town board for you: %s." % [g.PLAYER_NAME, String(b["title"]).to_lower()], "bounty_posted")
	return "You pinned up \"%s\" for %s." % [b["title"], Cast.display_name(who)]


static func _posted(b: Dictionary) -> void:
	_g().notify("bounty_posted", {"id": b["id"], "by": b["by"], "for": b["who"]})
	_spawn_soon()


## Named bounties: a villager hints, then it goes up as soon as there's room.
static func hint(id: String) -> void:
	if not NAMED.has(id) or named_status(id) != "":
		return
	var n: Dictionary = NAMED[id]
	var g := _g()
	st()["named"][id] = "hinted"
	g.remember_for(n["who"], String(n["hint_fact"]) % g.PLAYER_NAME, "bounty_hint")
	Gossip.start(n["who"], n["hint_news"])
	_post_named(id)


static func _post_named(id: String, force := false) -> Dictionary:
	if named_status(id) != "hinted" or (open_count() >= CAP and not force):
		return {}
	var n: Dictionary = NAMED[id]
	var b := {"id": id, "who": n["who"], "title": n["title"], "why": n["why"], "kind": "named",
		"area": n["area"], "monster": n["monster"], "item": "", "need": 1, "have": 0, "taken": false,
		"day": _g().day, "by": n["who"], "gold": int(n["gold"]), "friend": int(n["friend"]), "skill": n["skill"], "xp": int(n["xp"])}
	board().append(b)
	st()["named"][id] = "posted"
	_posted(b)
	return b


# ---------- progress and finishing ----------

## How far along a bounty is: fetch bounties count what you carry right now.
static func progress(b: Dictionary) -> int:
	if b["kind"] == "fetch":
		return mini(int(_g().count(b["item"])), int(b["need"]))
	return mini(int(b["have"]), int(b["need"]))


static func is_ready(b: Dictionary) -> bool:
	return progress(b) >= int(b["need"])


static func take(id: String) -> bool:
	var b := find(id)
	if b.is_empty():
		return false
	b["taken"] = true
	return true


## Finish a bounty. finisher "player": you get the rewards (fetch items are handed over).
## Any villager id: they did it (a bounty you posted that nobody took). Returns a line, or "".
static func complete(id: String, finisher := "player") -> String:
	var b := find(id)
	if b.is_empty():
		return ""
	var g := _g()
	var who: String = b["who"]
	var you := finisher == "player"
	if you and b["kind"] == "fetch":
		if not is_ready(b):
			return ""
		for i in int(b["need"]):
			g.take_one(b["item"])
	board().erase(b)
	st()["done"][id] = times_done(id) + 1
	st()["last"][id] = g.day
	var line := ""
	if you:
		g.gold += int(b["gold"])
		g.befriend_id(who, int(b["friend"]))
		Skills.add_xp(String(b["skill"]), int(b["xp"]), "bounty")
		line = "Bounty done: %s. %s thanks you. +%dg" % [b["title"], Cast.display_name(who), int(b["gold"])]
	else:
		if b["by"] == "player":
			g.befriend_id(who, 3)  # you still got them help
		line = "%s took care of \"%s\"." % [Cast.display_name(finisher), b["title"]]
	if b["kind"] == "named":
		_named_mark(id, finisher)
	elif you:
		g.remember_for(who, "%s answered your notice on the town board: %s." % [g.PLAYER_NAME, String(b["title"]).to_lower()], "bounty_done")
		Gossip.start(who, "%s answered %s's notice on the town board (%s)" % [g.PLAYER_NAME, Cast.display_name(who), String(b["title"]).to_lower()],
			"you answered %s's notice on the town board" % Cast.display_name(who))
	else:
		g.remember_for(who, "%s answered your notice on the town board: %s. %s had pinned it up for you." %
			[Cast.display_name(finisher), String(b["title"]).to_lower(), g.PLAYER_NAME], "bounty_done")
		Gossip.start(finisher, "%s answered a notice %s pinned up for %s" % [Cast.display_name(finisher), g.PLAYER_NAME, Cast.display_name(who)])
	g.notify("bounty_done", {"id": id, "by": finisher, "for": who})
	g.changed.emit()
	return line


## A named bounty leaves its mark: a trophy on the board, a memory, a good rumor.
static func _named_mark(id: String, finisher: String) -> void:
	var g := _g()
	var n: Dictionary = NAMED[id]
	var hero: String = g.PLAYER_NAME if finisher == "player" else Cast.display_name(finisher)
	st()["named"][id] = "done"
	st()["trophies"].append({"id": id, "day": g.day, "text": "%s (%s, day %d)" % [n["trophy"], hero, g.day]})
	g.remember_for(n["who"], String(n["done_fact"]) % hero, "bounty_named")
	Gossip.start(n["who"], String(n["done_news"]) % hero, n["done_you"] if finisher == "player" else "")


## Beat a named monster that wasn't on the board (no hint yet, or the board was full): it still counts,
## and its villager pays up when they hear.
static func _named_defeated(id: String) -> void:
	var b := find(id)
	if not b.is_empty():
		b["have"] = 1
		_g().toast.emit("%s: done! Turn it in at the town board or tell %s." % [b["title"], Cast.display_name(b["who"])])
		return
	st()["named"][id] = "hinted"
	b = _post_named(id, true)
	b["have"] = 1
	_g().toast.emit(complete(id))


# ---------- hooks ----------

static func attach(main: Node) -> void:
	_main = main


static func use_object(main: Node, obj: Dictionary, _slot: Dictionary) -> bool:
	if obj.get("use", "") != "board":
		return false
	_main = main
	show_board(main)
	return true


static func on_event(name: String, data: Dictionary) -> void:
	var g := _g()
	match name:
		"area_entered":
			var a := String(data.get("area", ""))
			st()["seen"][a] = g.day
			if a.begins_with("cave") and Mine.floor_of(a) >= 3:
				hint("slime_king")
			_spawn_soon()
		"day_started":
			_spawn_soon()
		"monster_defeated":
			var a := String(data.get("area", ""))
			var kind := String(data.get("kind", ""))
			if a == "forest":
				st()["forest_clear"] = g.day
			for b in board():
				if b["kind"] == "defeat" and b["area"] == a and (b["monster"] == "" or b["monster"] == kind):
					b["have"] = mini(int(b["have"]) + 1, int(b["need"]))
					if int(b["have"]) == int(b["need"]):
						g.toast.emit("%s: done! Turn it in at the town board or tell %s." % [b["title"], Cast.display_name(b["who"])])
			for id in NAMED:
				if NAMED[id]["monster"] == kind and named_status(id) != "done":
					_named_defeated(id)
		"talked":
			if TALK_TURN_IN:
				var who := String(data.get("who", ""))
				for b in board().duplicate():
					if b["who"] == who and is_ready(b):
						g.toast.emit(complete(b["id"]))


## Each night: note which troubles are real, let villagers post the ones they've waited on, drop the ones
## that went away by themselves, and let a villager pick up an old bounty you posted that nobody took.
static func overnight() -> void:
	var g := _g()
	var s := st()
	for b in board().duplicate():  # crows leave once there's nothing left to eat
		if b["kind"] != "named" and b["id"] == "crows" and problem("crows").is_empty():
			board().erase(b)
	for id in TOWN:
		if problem(id).is_empty():
			s["since"].erase(id)
		elif not s["since"].has(id):
			s["since"][id] = g.day
	for b in board().duplicate():
		if b["by"] == "player" and not b["taken"] and g.day - int(b["day"]) >= HELPER_DAYS:
			complete(b["id"], _helper_for(b["who"]))
	for id in NAMED:
		var n: Dictionary = NAMED[id]
		if n.has("gate_combat") and Skills.skill_level("combat") >= int(n["gate_combat"]):
			hint(id)
		_post_named(id)
	for id in TOWN:
		if open_count() >= CAP:
			break
		if postable(id) and s["since"].has(id) and g.day - int(s["since"][id]) >= int(TOWN[id]["patience"]):
			post(id)


static func _helper_for(who: String) -> String:
	for h in HELPERS:
		if h != who:
			return h
	return "bram"


# ---------- monsters this system puts in the world ----------

## Crows on the farm while the crow bounty is up; a named monster at its spot while it's hinted or posted.
## Runs a frame after an area change, once monsters.gd has spawned the area's own set.
static func _spawn_soon() -> void:
	if _main == null or not is_instance_valid(_main) or not _main.is_inside_tree():
		return
	_main.get_tree().process_frame.connect(func(): spawn_extras(), CONNECT_ONE_SHOT)


static func spawn_extras() -> int:
	if _main == null or not is_instance_valid(_main) or _main.get("monsters") == null:
		return 0
	var mon = _main.monsters
	var made := 0
	var crows := find("crows")
	if mon.area == "farm" and not crows.is_empty():
		var want := mini(4, int(crows["need"]) - int(crows["have"])) - _count(mon, "crow")
		for i in want:
			if not mon.spawn("crow").is_empty():
				made += 1
	for id in NAMED:
		var n: Dictionary = NAMED[id]
		if n.has("spawn") and mon.area == n["area"] and named_status(id) in ["hinted", "posted"] and _count(mon, n["monster"]) == 0:
			var at := Vector2i(int(n["spawn"][0]), int(n["spawn"][1]))
			if not mon.spawn(n["monster"], at).is_empty():
				made += 1
	return made


static func _count(mon, kind: String) -> int:
	var n := 0
	for m in mon.list:
		if m["kind"] == kind:
			n += 1
	return n


# ---------- the board ----------

static func header() -> String:
	var who := "[i]The mayor keeps this board now.[/i]" if Hooks.unlocked("mayor") else "[i]Notes pinned up by Wren from the post office.[/i]"
	return who + "\n[b]Flower Festival[/b] soon in the square. [b]Fresh bread[/b] at Mira's cart, 11 to 4."


static func reward_text(b: Dictionary) -> String:
	return "%dg, %s's thanks, %d %s XP" % [int(b["gold"]), Cast.display_name(b["who"]), int(b["xp"]), String(b["skill"]).capitalize()]


static func progress_text(b: Dictionary) -> String:
	var p := progress(b)
	var n := int(b["need"])
	match b["kind"]:
		"fetch":
			return "You have %d of %d %s." % [p, n, String(_g().item_name(b["item"])).to_lower()]
		"named":
			return "Done! Turn it in." if p >= n else "Not beaten yet."
	return "%d of %d beaten." % [p, n] + (" Done! Turn it in." if p >= n else "")


static func board_text() -> String:
	var lines := [header(), ""]
	if board().is_empty():
		lines.append("No bounties up. All quiet in Willowbrook.")
	for b in board():
		var tag := "  [color=#3a7a3a]ready![/color]" if is_ready(b) else ("  (yours)" if b["taken"] else "")
		var by := "" if b["by"] != "player" else ", pinned up by you"
		lines.append("[b]%s[/b]  %s%s.  %d/%d%s" % [b["title"], Cast.display_name(b["who"]), by, progress(b), int(b["need"]), tag])
	if not st()["trophies"].is_empty():
		var t: PackedStringArray = []
		for x in st()["trophies"]:
			t.append(String(x["text"]))
		lines.append("[b]Trophies:[/b] " + "; ".join(t))
	return "\n".join(lines)


static func show_board(main: Node) -> void:
	var hud = main.hud
	var ch := []
	for b in board():
		var id: String = b["id"]
		ch.append({"label": b["title"], "fn": func(): show_bounty(main, id)})
	if can_post():
		ch.append({"label": "Pin up a bounty", "fn": func(): show_post(main)})
	ch.append({"label": "Close", "fn": hud.close_dialog, "esc": true})
	hud.show_dialog({"title": "Mayor's board" if Hooks.unlocked("mayor") else "Town notice board", "text": board_text(), "choices": ch})


static func show_bounty(main: Node, id: String) -> void:
	var hud = main.hud
	var b := find(id)
	if b.is_empty():
		show_board(main)
		return
	var by := "Posted by %s" % Cast.display_name(b["who"])
	if b["by"] == "player":
		by = "Pinned up by you, for %s" % Cast.display_name(b["who"])
	var text := "%s, day %d.\n\"%s\"\n[b]Reward:[/b] %s\n[b]Progress:[/b] %s" % [by, int(b["day"]), b["why"], reward_text(b), progress_text(b)]
	var ch := []
	ch.append({"label": "Turn it in", "disabled": not is_ready(b), "fn": func():
		var line := complete(id)
		show_board(main)
		hud.toast(line)})
	if not b["taken"]:
		ch.append({"label": "I'll take it", "fn": func():
			take(id)
			hud.toast("You took \"%s\". Anyone can still help." % b["title"])
			show_bounty(main, id)})
	ch.append({"label": "Back", "fn": func(): show_board(main), "esc": true})
	hud.show_dialog({"title": b["title"], "text": text, "choices": ch})


static func show_post(main: Node) -> void:
	var hud = main.hud
	var ch := []
	var text := "Who needs a hand that nobody's offered?"
	if open_count() >= CAP:
		text = "The board is full. Finish something first."
	else:
		for id in current_problems():
			var pid: String = id
			ch.append({"label": "For %s: %s" % [Cast.display_name(TOWN[id]["who"]), _make(id)["title"]], "fn": func():
				var line := player_post(pid)
				show_board(main)
				hud.toast(line)})
		if ch.is_empty():
			text = "Nobody has trouble you know of right now."
		else:
			var needs: PackedStringArray = []
			for id in current_problems():
				needs.append(NEED_LINES[id])
			text += "\n" + "\n".join(needs)
	ch.append({"label": "Back", "fn": func(): show_board(main), "esc": true})
	hud.show_dialog({"title": "Pin up a bounty", "text": text, "choices": ch})


# ---------- debug console ----------

static func debug_help() -> Array:
	return [["bounties", "the town board: bounties, troubles, named, trophies"],
		["bounty <id>", "post a town or named bounty now (%s)" % "|".join(TOWN.keys() + NAMED.keys())],
		["bdone <id>", "finish a bounty on the board as you (rewards)"],
		["named [id]", "named bounties and their state; with an id, drop its hint"]]


static func debug_command(cmd: String, args: Array) -> String:
	match cmd:
		"bounties":
			var rows: PackedStringArray = ["Board (%d/%d):" % [open_count(), CAP]]
			for b in board():
				rows.append("  %s  %s  %d/%d%s  by %s" % [b["id"], b["title"], progress(b), int(b["need"]), " taken" if b["taken"] else "", b["by"]])
			var tr: PackedStringArray = []
			for id in TOWN:
				var p := problem(id)
				if not p.is_empty():
					tr.append("%s(since %s)" % [id, str(st()["since"].get(id, "-"))])
			rows.append("Troubles: " + (", ".join(tr) if not tr.is_empty() else "none"))
			rows.append("Named: " + str(st()["named"]))
			rows.append("Done: " + str(st()["done"]))
			rows.append("Posting: " + ("yes" if can_post() else "no (unlock town_board)"))
			return "\n".join(rows)
		"bounty":
			if args.is_empty():
				return "bounty <%s>" % "|".join(TOWN.keys() + NAMED.keys())
			var id := String(args[0])
			if NAMED.has(id):
				if named_status(id) == "done":
					return "%s is already done." % id
				if named_status(id) == "":
					hint(id)
				var nb := _post_named(id, true)
				return "Posted %s." % id if not nb.is_empty() or not find(id).is_empty() else "Couldn't post %s." % id
			if not TOWN.has(id):
				return "No bounty '%s'." % id
			var pb := post(id, "", true)
			return "Posted %s: %s (%d on the board)." % [id, pb["title"], open_count()]
		"bdone":
			if args.is_empty():
				return "bdone <id>"
			var db := find(String(args[0]))
			if db.is_empty():
				return "No bounty '%s' on the board." % args[0]
			db["have"] = int(db["need"])
			if db["kind"] == "fetch":
				_g().inv[db["item"]] = maxi(int(_g().inv.get(db["item"], 0)), int(db["need"]))
			return complete(String(args[0]))
		"named":
			if not args.is_empty():
				if not NAMED.has(String(args[0])):
					return "No named bounty '%s'." % args[0]
				hint(String(args[0]))
				return "%s: %s" % [args[0], named_status(String(args[0]))]
			var out: PackedStringArray = []
			for id in NAMED:
				out.append("%s: %s" % [id, named_status(id) if named_status(id) != "" else "not heard of yet"])
			return "\n".join(out)
	return ""
