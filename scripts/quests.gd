## Quests: the four job quest lines (docs/design/job-quests.md, docs/design/quests/*.md) as data, a tracker
## that checks every objective in game code, the quest log (J or the Quests button) and debug commands.
## Plugs in through hooks.gd only. The AI never decides anything here: it may only write villager lines.
##
## Flow: a line's next chapter is AVAILABLE when the previous one is done and its gate passes (lead skill level,
## plus optional season / story flags / town approval). Its giver offers it in their talk menu (a "Quest: ..."
## choice, via Hooks.talk_choices); chapters with no giver start by themselves. While a chapter is ACTIVE, game
## events (Game.notify) and state checks move its objectives. When all are met it completes on the spot:
## rewards (Hooks.unlock ids from BUILD_PLAN.md, gold, items, friendship), story flags, villager memories,
## gossip, a toast, the events chapter_done / line_done, and a closing scene shown once no dialog is open.
##
## Saved state, Hooks.state("quests") (JSON-friendly):
##   unlocks:  {id: true}                      (hooks.gd reads this; Hooks.unlock writes it)
##   lines:    {line: {done: chapters finished, active: chapter in progress or 0, prog: [per objective]}}
##             prog entry: {n: count (or latched value), set: {key: true}, day: day the set started}
##   deepest:  deepest Old Mine floor ever reached     ate_day: last day you ate a dish
##   approval: last town approval heard (-1 unknown)   queue: [[line, n], ...] closing scenes not shown yet
##
## Objective types (TEMPLATE.md), each {type, text, ...}. "after": true = only counts once the objectives
## before it are met. "or_flag": "<flag>" = also met when that Story flag is set.
##   have {item, n}            items carried (latched once met). item: id, "prefix_*", "any", or [ids]
##   give {who, item, n}       gifts (gift event) or the "Quest: ..." hand-over choice in who's talk menu
##   talk {who}                who: id, "every" (all villagers), or [ids]; "same_day": true resets each day
##   visit {spots, hours}      Cast.SPOTS names or area ids; "same_day"; hours [from, to) optional
##   cook {dish, quality, n, different}   cooked {dish, quality}
##   eat {dish, n}             ate {dish}
##   catch {fish, n}           fish_caught {fish}; fish: id, "any", "river", "pond"
##   craft {item, n}           crafted {item}, smelted {bar, n}, map_made (floor_map), lantern_lit (lantern)
##   reach_floor {floor}       deepest floor reached (area_entered caveN)
##   clear_floor {floor, fed}  floor_cleared {floor}; floor 0 = any; fed = you ate a dish earlier that day
##   ship {item, n, or_give}   shipped {item, n}; or_give: villager who may take it by hand instead
##   friendship {who, min}     Game.memory_of(who).friendship
##   learn_fact {who, kind}    fact_learned {who, kind}, or the "Ask what they want" choice (kind "want")
##   host {event, guests}      catered {event} (guests checked if the event sends them)
##   post_bounty {n}           bounty_posted        bounty_done {n}   bounty_done
##   upgrade {tool, n}         upgraded {tool}      order {n}         order_done
##   approval {min}            town approval        flag {name}       Story flag set
##   skill {skill, level}      Skills.skill_level   unlocked {id}     Hooks.unlocked
##   event {event, match, n}   any Game.notify event whose data matches
extends RefCounted

const ORDER := ["cook", "delver", "smith", "politician"]
## The bottom of the Old Mine for the delver finale. The built mine has 5 floors; delving.gd may add more.
## Adjust when the deep floors land (workstream 8).
const BOTTOM_FLOOR := 10
const SET_TYPES := ["talk", "visit", "learn_fact"]
const STATE_TYPES := ["have", "reach_floor", "friendship", "approval", "flag", "skill", "unlocked"]

## What each villager tells you when you ask what they want (politician chapter 2). Game-owned facts.
const WANTS := {
	"juniper": "Honestly? A greenhouse. Grandma's pumpkins deserve a winter too.",
	"mira": "A second oven. Some mornings I'm baking for the whole square with one.",
	"bram": "I'd like to see my old rowboat back on the river before my knees give out.",
	"wren": "A bicycle with a big basket. My knee would thank me every single morning.",
}

const LINES := {
	"cook": {
		"job": "Cook", "name": "The town kitchen", "lead": "farming", "goal": "Head chef: feed the whole town",
		"chapters": [
			{"title": "Mira's kitchen", "giver": "mira", "gate": {"level": 6},
			 "hook": "I have more orders than hands today. You grow the best carrots in town. Ever cooked them?",
			 "accept": "Wonderful! Cook a few dishes and bring me one to taste.",
			 "objectives": [
				{"type": "cook", "dish": "any", "n": 3, "text": "Cook 3 dishes"},
				{"type": "give", "who": "mira", "item": "dish_*", "n": 1, "text": "Bring Mira a dish you cooked",
				 "thanks": "Oh, that's good. That's really good."}],
			 "rewards": {"unlock": ["cook_minigame"], "friend": {"mira": 5}},
			 "reward_text": "The cooking minigame and gold-quality dishes. Mira +5.",
			 "remember": {"mira": "{player} helped in the kitchen and has a knack for it."},
			 "gossip": {"source": "mira", "news": "{player} cooked at the bakery", "news_you": "you cooked at the bakery"},
			 "done": "Mira hands you a spare apron. \"Keep it. You'll be back.\""},
			{"title": "Fresh from the river", "giver": "bram", "gate": {"level": 6},
			 "hook": "There was a fish stew they made when I was young. Nobody makes it any more. River fish, mind.",
			 "accept": "Two good river fish. Then we'll see if you can cook.",
			 "objectives": [
				{"type": "catch", "fish": "river", "n": 2, "text": "Catch 2 river fish"},
				{"type": "cook", "dish": "dish_fish_stew", "n": 1, "text": "Cook a fish stew"},
				{"type": "give", "who": "bram", "item": "dish_fish_stew", "n": 1, "text": "Bring Bram the fish stew",
				 "thanks": "...Just like it used to be."}],
			 "rewards": {"unlock": ["fillet"], "friend": {"bram": 5}},
			 "reward_text": "The fillet cut and fish recipes. Bram +5.",
			 "remember": {"bram": "{player} made the fish stew just like it used to be."},
			 "done": "Bram is quiet for a while, then asks for seconds."},
			{"title": "Food for the mine", "giver": "juniper", "gate": {"level": 8},
			 "hook": "I hear the Old Mine gets cold, and the days down there are long. Nobody fights well hungry.",
			 "accept": "Pack something good. Eat it before you go down.",
			 "objectives": [
				{"type": "cook", "dish": "dish_packed_lunch", "quality": 1, "n": 1, "text": "Cook a silver-or-better packed lunch"},
				{"type": "eat", "dish": "any", "n": 1, "text": "Eat a meal"},
				{"type": "clear_floor", "floor": 0, "fed": true, "after": true, "text": "Clear an Old Mine floor on a full stomach"}],
			 "rewards": {"unlock": ["buff_meals"]},
			 "reward_text": "Buff meals: dish quality sets how strong and long the buff is.",
			 "done": "You come home tired but not starving. That's new."},
			{"title": "The festival feast", "giver": "mira", "gate": {"level": 8, "season": "spring"},
			 "hook": "The usual festival cook can't do it this year. Would you cook for the flower festival?",
			 "accept": "Four good dishes, all different. And set the table for the festival.",
			 "objectives": [
				{"type": "cook", "dish": "any", "quality": 1, "n": 4, "different": true, "text": "Cook 4 different silver-or-better dishes"},
				{"type": "host", "event": "flower_festival", "text": "Host the flower festival table"}],
			 "rewards": {"unlock": ["catering"], "friend": {"all": 3}},
			 "reward_text": "Catering for pay. Everyone +3.",
			 "choice": [
				{"label": "Cook everyone's favorite", "text": "Everyone got the dish they love.", "rewards": {"friend": {"all": 3}}},
				{"label": "Cook something new", "text": "Mira writes the new recipe down.", "flags": ["cook_new_recipe"]}],
			 "gossip": {"source": "wren", "news": "{player}'s festival food was the best in years", "news_you": "your festival food was the best in years"},
			 "done": "People are still talking about it the next morning."},
			{"title": "Head chef", "giver": "mira", "gate": {"level": 10},
			 "hook": "The whole town, one table. Think you can do it?",
			 "accept": "Six gold dishes, all different, and everyone at the table.",
			 "objectives": [
				{"type": "cook", "dish": "any", "quality": 2, "n": 6, "different": true, "text": "Cook 6 different gold dishes"},
				{"type": "host", "event": "town_feast", "text": "Host the town feast"}],
			 "rewards": {"unlock": ["head_chef"]},
			 "reward_text": "Your own kitchen counter at home. Mastered recipes auto-cook at gold.",
			 "flags": ["cook_done"],
			 "remember": {"all": "{player} fed the whole town."},
			 "done": "Mira raises a cup to you. \"Head chef.\""},
		],
	},
	"delver": {
		"job": "Delver", "name": "The Old Mine", "lead": "exploration", "goal": "Reach the bottom and learn why it closed",
		"chapters": [
			{"title": "Down the ladder", "giver": "bram", "gate": {"level": 3},
			 "hook": "The Old Mine? Nobody's been past the third floor in years.",
			 "accept": "Go and look. Then come tell me what you saw.",
			 "objectives": [
				{"type": "reach_floor", "floor": 3, "text": "Reach floor 3 of the Old Mine"},
				{"type": "talk", "who": "bram", "after": true, "text": "Tell Bram what you saw"}],
			 "rewards": {"unlock": ["ore_map"]},
			 "reward_text": "Ore veins show on your map.",
			 "remember": {"bram": "{player} has been down to floor 3 of the Old Mine."},
			 "done": "\"Floor three. Huh. Then you've seen the old lamps.\""},
			{"title": "Lights out", "giver": "bram", "gate": {"level": 3},
			 "hook": "Below floor three it's pitch dark. The old miners burned sunflower oil.",
			 "accept": "Sunflowers, a press, a lantern. Then go down.",
			 "objectives": [
				{"type": "have", "item": "sunflower", "n": 5, "text": "Have 5 sunflowers"},
				{"type": "craft", "item": "lantern_oil", "n": 1, "text": "Press lantern oil"},
				{"type": "craft", "item": "lantern", "n": 1, "text": "Light a lantern"},
				{"type": "reach_floor", "floor": 5, "text": "Reach floor 5"}],
			 "rewards": {"unlock": ["lantern"]},
			 "reward_text": "The lantern: dark floors become playable.",
			 "done": "The lantern catches old tool marks on the walls."},
			{"title": "The locked stairs", "giver": "", "gate": {"level": 6},
			 "hook": "A floor with a sealed stairway, and something guarding it.",
			 "objectives": [
				{"type": "clear_floor", "floor": 5, "text": "Clear the guarded floor (5)"}],
			 "rewards": {"unlock": ["deep_stairs"]},
			 "reward_text": "Stairs to the deep floors.",
			 "gossip": {"source": "bram", "news": "{player} got past the sealed stairs", "news_you": "you got past the sealed stairs"},
			 "done": "The stairs groan open. Cold air comes up from below."},
			{"title": "Maps for sale", "giver": "juniper", "gate": {"level": 6},
			 "hook": "Maps sell. People are curious. I'll put yours on the stall.",
			 "accept": "Draw me some floors, and keep your ears open.",
			 "objectives": [
				{"type": "craft", "item": "floor_map", "n": 3, "text": "Make 3 floor maps"},
				{"type": "ship", "item": "floor_map", "n": 1, "or_give": "juniper", "text": "Sell a map (ship one or give it to Juniper)",
				 "thanks": "Oh, this'll sell by noon."},
				{"type": "flag", "name": "rumor_hidden_floor", "text": "Hear the rumor about a hidden floor"}],
			 "rewards": {"unlock": ["map_selling"]},
			 "reward_text": "Map selling; hidden floors appear.",
			 "done": "Someone remembers their grandfather talking about a floor that isn't on any map."},
			{"title": "The deep floor", "giver": "", "gate": {"level": 10},
			 "hook": "The hidden floor leads to the bottom.",
			 "objectives": [
				{"type": "reach_floor", "floor": BOTTOM_FLOOR, "text": "Reach the bottom of the Old Mine"},
				{"type": "flag", "name": "mine_secret_found", "text": "Find out why the mine closed"}],
			 "rewards": {"unlock": ["delver_done"], "items": {"amethyst": 3}},
			 "reward_text": "The mine's secret, and rare ore for the town rebuild.",
			 "flags": ["delver_done"],
			 "remember": {"bram": "{player} found out why the Old Mine closed."},
			 "done": "You climb out with the answer, and something worth bringing to town."},
		],
	},
	"smith": {
		"job": "Smith", "name": "Relight the forge", "lead": "combat", "goal": "Master smith: forge the ironwork for the rebuild",
		"chapters": [
			{"title": "A cold forge", "giver": "bram", "gate": {"level": 3},
			 "hook": "The town forge has been cold for years. A forge wants fire, and someone stubborn.",
			 "accept": "Ten wood and five lumps of ore. Bring them to me.",
			 "objectives": [
				{"type": "give", "who": "bram", "item": "wood", "n": 10, "text": "Bring Bram 10 wood", "thanks": "That'll get her warm."},
				{"type": "give", "who": "bram", "item": ["copper", "iron"], "n": 5, "text": "Bring Bram 5 ore (copper or iron)",
				 "thanks": "Good ore. She'll be glad of it."}],
			 "rewards": {"unlock": ["forge"]},
			 "reward_text": "The forge, and your first weapon upgrade.",
			 "gossip": {"source": "bram", "news": "the forge is lit again, thanks to {player}", "news_you": "you got the forge lit again"},
			 "done": "Smoke from the forge chimney. Half the town comes to look."},
			{"title": "Bars and blades", "giver": "bram", "gate": {"level": 3},
			 "hook": "Raw ore is no use to anyone. You need bars.",
			 "accept": "Five iron bars. Then put a better edge on your tools.",
			 "objectives": [
				{"type": "craft", "item": "iron_bar", "n": 5, "text": "Smelt 5 iron bars"},
				{"type": "upgrade", "tool": ["pick", "axe"], "n": 1, "text": "Upgrade your pickaxe or axe"}],
			 "rewards": {"unlock": ["smelting"]},
			 "reward_text": "Smelting and tool upgrades.",
			 "done": "The new edge bites deeper. You feel it in your arms."},
			{"title": "Water without the can", "giver": "juniper", "gate": {"level": 6},
			 "hook": "Could you make something that waters a field by itself? I'd sell every seed I have.",
			 "accept": "A sprinkler! Show me when it works.",
			 "objectives": [
				{"type": "craft", "item": "sprinkler", "n": 1, "text": "Build a sprinkler"}],
			 "rewards": {"unlock": ["sprinklers"], "friend": {"juniper": 5}},
			 "reward_text": "Sprinklers, and a better hoe and can. Juniper +5.",
			 "done": "You wake to a field already watered."},
			{"title": "The order book", "giver": "bram", "gate": {"level": 6},
			 "hook": "Folk keep asking you for things. Time for a proper order book.",
			 "accept": "Fill three orders, on time.",
			 "objectives": [
				{"type": "order", "n": 3, "text": "Fill 3 villager orders on time"}],
			 "rewards": {"unlock": ["order_board"]},
			 "reward_text": "The order board; regulars pay more.",
			 "done": "Your name is on a little sign by the forge door."},
			{"title": "Master smith", "giver": "", "gate": {"level": 10},
			 "hook": "The first rebuild project needs ironwork nobody in town can make.",
			 "objectives": [
				{"type": "craft", "item": "ironwork", "n": 1, "text": "Forge the rebuild ironwork"}],
			 "rewards": {"unlock": ["masterwork"]},
			 "reward_text": "Masterwork upgrades: a chance of a bonus on any upgrade.",
			 "flags": ["smith_done"],
			 "remember": {"all": "{player} forged the ironwork for the rebuild."},
			 "done": "Bram runs a hand over the work. \"Better than mine.\""},
		],
	},
	"politician": {
		"job": "Politician", "name": "Mayor of Willowbrook", "lead": "speech", "goal": "Win the election",
		"chapters": [
			{"title": "The mail route", "giver": "wren", "gate": {"level": 3},
			 "hook": "My knee's sore today. Ride the route with me? You'll meet everybody.",
			 "accept": "Farmyard, stall, post office, pond, square. And say hello to everyone, all in one day!",
			 "objectives": [
				{"type": "visit", "spots": ["yard", "stall", "post", "pond", "square"], "same_day": true,
				 "text": "Visit every stop on Wren's route in one day"},
				{"type": "talk", "who": "every", "same_day": true, "text": "Talk to every villager in one day"}],
			 "rewards": {"unlock": ["rumor_view"]},
			 "reward_text": "See which rumors are going around, and who has heard them.",
			 "remember": {"wren": "{player} rode the mail route with me."},
			 "done": "\"Now you know where everyone is and when. That's half of it.\""},
			{"title": "Hear them out", "giver": "wren", "gate": {"level": 3},
			 "hook": "Everyone wants something. Most never say it.",
			 "accept": "Ask them. You'd be surprised who answers.",
			 "objectives": [
				{"type": "learn_fact", "who": "every", "kind": "want", "text": "Learn what each villager wants"}],
			 "rewards": {"unlock": ["social_web"]},
			 "reward_text": "The social web: who likes, owes and needs whom.",
			 "done": "You could draw the whole town on a napkin now."},
			{"title": "A favor for a favor", "giver": "any", "gate": {"level": 6},
			 "hook": "You know, I could use a hand, and I think someone else could too. We just never talk.",
			 "accept": "Get us talking. Maybe over supper.",
			 "objectives": [
				{"type": "event", "event": "favor_brokered", "n": 1, "or_flag": "favor_brokered", "text": "Introduce two villagers who can help each other"},
				{"type": "host", "event": "harvest_supper", "guests": 3, "text": "Host a harvest supper for 3 or more"}],
			 "rewards": {"unlock": ["brokering"]},
			 "reward_text": "Brokering favors, and hosting.",
			 "gossip": {"source": "wren", "news": "{player} got two neighbors talking again", "news_you": "you got two neighbors talking again"},
			 "done": "Two people who didn't speak last month are sharing a table."},
			{"title": "Trouble on the board", "giver": "any", "gate": {"level": 6},
			 "hook": "Something's been bothering me, and nobody's offered to help.",
			 "accept": "If you could get the word out, I'd be grateful.",
			 "objectives": [
				{"type": "post_bounty", "n": 1, "text": "Post a bounty for their problem"},
				{"type": "bounty_done", "n": 1, "after": true, "text": "See the bounty finished (by anyone)"},
				{"type": "flag", "name": "feud_settled", "text": "Settle a feud between two villagers"}],
			 "rewards": {"unlock": ["town_board"]},
			 "reward_text": "The town board.",
			 "done": "People start bringing problems to you first."},
			{"title": "Election day", "giver": "wren", "gate": {"level": 10, "approval": 50},
			 "hook": "Someone ought to run for mayor. Why not you?",
			 "accept": "Talk to everyone before the vote. Every single one.",
			 "objectives": [
				{"type": "talk", "who": "every", "text": "Campaign: talk to every villager"},
				{"type": "event", "event": "election", "match": {"won": true}, "n": 1, "after": true, "text": "Win the election"}],
			 "rewards": {"unlock": ["mayor"]},
			 "reward_text": "Mayor: call rebuild votes, run the town board and festivals.",
			 "flags": ["mayor"],
			 "remember": {"all": "{player} is the mayor."},
			 "done": "Wren delivers the result herself, grinning."},
		],
	},
}

static var _main: Node = null
static var _busy := false
static var _again := false
static var _log_open := false   # the quest log is the dialog on screen
static var _scene_open := false  # a closing scene is the dialog on screen
static var _button: Button = null


static func _g() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Game")


static func _story() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Story")


static func _flag(f: String) -> bool:
	var s := _story()
	return s != null and s.flags.has(f)


static func _fill(t) -> String:
	return String(t).replace("{player}", _g().PLAYER_NAME)


# ---------- state ----------

static func new_state() -> Dictionary:
	var lines := {}
	for l in ORDER:
		lines[l] = {"done": 0, "active": 0, "prog": []}
	return {"unlocks": {}, "lines": lines, "deepest": 0, "ate_day": 0, "approval": -1, "queue": []}


## The saved state, with anything missing filled in (Hooks.unlock may have made it with only "unlocks").
static func st() -> Dictionary:
	var s: Dictionary = Hooks.state("quests")
	var fresh := new_state()
	for k in fresh:
		if not s.has(k):
			s[k] = fresh[k]
	for l in ORDER:
		if not s["lines"].has(l):
			s["lines"][l] = fresh["lines"][l]
	return s


static func line_state(line: String) -> Dictionary:
	return st()["lines"][line]


## Chapters finished in a line (quest.<line> in the design docs).
static func done_count(line: String) -> int:
	return int(line_state(line)["done"])


## The chapter in progress, or 0.
static func active(line: String) -> int:
	return int(line_state(line)["active"])


static func chapter(line: String, n: int) -> Dictionary:
	var chs: Array = LINES[line]["chapters"]
	return chs[n - 1] if n >= 1 and n <= chs.size() else {}


## The active chapter's progress list, rebuilt if it doesn't match the chapter (old save, edited data).
static func _prog(line: String) -> Array:
	var ls := line_state(line)
	var n := int(ls["active"])
	if n == 0:
		return []
	var c := chapter(line, n)
	if (ls["prog"] as Array).size() != (c["objectives"] as Array).size():
		ls["prog"] = _new_prog(c)
	return ls["prog"]


static func chapter_id(line: String, n: int) -> String:
	return "%s_%d" % [line, n]


## Town approval: social.gd's saved value if it has one, else the last approval_changed we heard.
static func approval() -> float:
	var soc = _g().ext.get("social", {})
	if typeof(soc) == TYPE_DICTIONARY and soc.has("approval"):
		return float(soc["approval"])
	return float(st().get("approval", -1))


## Why chapter n of a line can't start yet ([] = it can).
static func gate_problems(line: String, n: int) -> Array:
	var out := []
	var c := chapter(line, n)
	if c.is_empty():
		return ["no such chapter"]
	if done_count(line) < n - 1:
		out.append("finish \"%s\" first" % chapter(line, n - 1)["title"])
	var g: Dictionary = c.get("gate", {})
	var lead: String = LINES[line]["lead"]
	var need := int(g.get("level", 0))
	var have := Skills.skill_level(lead)
	if have < need:
		out.append("needs %s %d (you're %d)" % [Skills.NAMES[lead], need, have])
	if g.has("season") and _g().season() != String(g["season"]):
		out.append("only in %s" % String(g["season"]).capitalize())
	for f in g.get("flags", []):
		if not _flag(String(f)):
			out.append("needs story flag %s" % f)
	if g.has("approval") and approval() < float(g["approval"]):
		out.append("needs town approval %d (now %d)" % [int(g["approval"]), maxi(0, int(approval()))])
	return out


## The chapter a line could start right now (0 = none: one is active, the line is done, or the gate is shut).
static func available(line: String) -> int:
	var n := done_count(line) + 1
	if active(line) != 0 or chapter(line, n).is_empty():
		return 0
	return n if gate_problems(line, n).is_empty() else 0


static func _giver_ok(giver: String, who: String) -> bool:
	return giver == who or (giver == "any" and who != "")


# ---------- objectives ----------

static func _new_prog(c: Dictionary) -> Array:
	var p := []
	for o in c["objectives"]:
		p.append({"n": 0, "set": {}, "day": _g().day})
	return p


static func _whos(o: Dictionary) -> Array:
	var w = o.get("who", "")
	if typeof(w) == TYPE_ARRAY:
		return w
	return Cast.everyone() if String(w) == "every" else [String(w)]


## Does an item id match an objective's item pattern?
static func _item_ok(pat, k: String) -> bool:
	if typeof(pat) == TYPE_ARRAY:
		for x in pat:
			if _item_ok(x, k):
				return true
		return false
	var s := String(pat)
	if s == "any" or s == "":
		return true
	if s.ends_with("*"):
		return k.begins_with(s.trim_suffix("*"))
	return s == k


static func _fish_ok(pat, k: String) -> bool:
	var s := String(pat) if typeof(pat) == TYPE_STRING else ""
	if (s == "river" or s == "pond") and Fishing.FISH.has(k):
		return String(Fishing.FISH[k]["spot"]) == s
	return _item_ok(pat, k)


## Concrete item ids you carry that match a pattern (for counting and handing over).
static func _item_keys(pat) -> Array:
	var g := _g()
	var out := []
	var keys: Array = g.inv.keys()
	keys.append_array(g.fishing["bag"].keys())
	for k in keys:
		if not out.has(k) and str(pat) != "any" and _item_ok(pat, String(k)) and g.count(String(k)) > 0:
			out.append(String(k))
	return out


static func _have(pat) -> int:
	var n := 0
	for k in _item_keys(pat):
		n += _g().count(k)
	return n


## How many an objective needs.
static func need(o: Dictionary) -> int:
	match String(o["type"]):
		"talk", "learn_fact":
			return _whos(o).size()
		"visit":
			return (o["spots"] as Array).size()
		"reach_floor":
			return int(o["floor"])
		"friendship", "approval":
			return int(o["min"])
		"skill":
			return int(o["level"])
		"flag", "unlocked", "host":
			return 1
	return int(o.get("n", 1))


## How far along an objective is (0..need).
static func progress(o: Dictionary, p: Dictionary) -> int:
	if o.has("or_flag") and _flag(String(o["or_flag"])):
		return need(o)
	if SET_TYPES.has(String(o["type"])) or o.get("different", false):
		if o.get("same_day", false) and int(p.get("day", 0)) != _g().day:
			return 0
		return mini(need(o), (p["set"] as Dictionary).size())
	return mini(need(o), int(p["n"]))


static func met(o: Dictionary, p: Dictionary) -> bool:
	return progress(o, p) >= need(o)


## The live value of a state objective (latched into prog by _check()).
static func _live(o: Dictionary) -> int:
	var g := _g()
	match String(o["type"]):
		"have":
			return _have(o["item"])
		"reach_floor":
			return int(st()["deepest"])
		"friendship":
			return g.memory_of(String(o["who"])).friendship
		"approval":
			return int(approval())
		"flag":
			return 1 if _flag(String(o["name"])) else 0
		"skill":
			return Skills.skill_level(String(o["skill"]))
		"unlocked":
			return 1 if Hooks.unlocked(String(o["id"])) else 0
	return 0


## Blocked by "after": an earlier objective isn't met yet.
static func _blocked(objs: Array, prog: Array, i: int) -> bool:
	if not objs[i].get("after", false):
		return false
	for j in i:
		if not met(objs[j], prog[j]):
			return true
	return false


static func _add_to_set(o: Dictionary, p: Dictionary, key: String) -> void:
	var day: int = _g().day
	if o.get("same_day", false) and int(p.get("day", 0)) != day:
		p["set"] = {}
	p["day"] = day
	p["set"][key] = true


## Move one objective for a game event.
static func _bump(o: Dictionary, p: Dictionary, name: String, d: Dictionary) -> void:
	var t := String(o["type"])
	match t:
		"give":
			if name == "gift" and _whos(o).has(String(d.get("who", ""))) and _item_ok(o["item"], String(d.get("item", ""))):
				p["n"] = int(p["n"]) + 1
		"talk":
			var who := String(d.get("who", ""))
			if name == "talked" and _whos(o).has(who):
				_add_to_set(o, p, who)
		"visit":
			var area := String(d.get("area", ""))
			if name == "area_entered" and (o["spots"] as Array).has(area) and _hours_ok(o):
				_add_to_set(o, p, area)
		"cook":
			var dish := String(d.get("dish", ""))
			if name == "cooked" and _item_ok(o.get("dish", "any"), dish) and int(d.get("quality", 0)) >= int(o.get("quality", 0)):
				if o.get("different", false):
					p["set"][dish] = true
				else:
					p["n"] = int(p["n"]) + 1
		"eat":
			if name == "ate" and _item_ok(o.get("dish", "any"), String(d.get("dish", ""))):
				p["n"] = int(p["n"]) + 1
		"catch":
			if name == "fish_caught" and _fish_ok(o.get("fish", "any"), String(d.get("fish", ""))):
				p["n"] = int(p["n"]) + 1
		"craft":
			var item := String(o["item"])
			if name == "crafted" and String(d.get("item", "")) == item:
				p["n"] = int(p["n"]) + int(d.get("n", 1))
			elif name == "smelted" and String(d.get("bar", "")) == item:
				p["n"] = int(p["n"]) + int(d.get("n", 1))
			elif name == "map_made" and item == "floor_map":
				p["n"] = int(p["n"]) + 1
			elif name == "lantern_lit" and item == "lantern":
				p["n"] = int(p["n"]) + 1
		"clear_floor":
			var f := int(o.get("floor", 0))
			if name == "floor_cleared" and (f == 0 or int(d.get("floor", -1)) == f):
				if not o.get("fed", false) or int(st()["ate_day"]) == _g().day:
					p["n"] = int(p["n"]) + 1
		"ship":
			if name == "shipped" and _item_ok(o["item"], String(d.get("item", ""))):
				p["n"] = int(p["n"]) + int(d.get("n", 1))
		"learn_fact":
			var who := String(d.get("who", ""))
			if name == "fact_learned" and _whos(o).has(who) and String(d.get("kind", "")) == String(o.get("kind", "")):
				_add_to_set(o, p, who)
		"host":
			if name == "catered" and String(d.get("event", "")) == String(o["event"]):
				if not d.has("guests") or int(d["guests"]) >= int(o.get("guests", 0)):
					p["n"] = int(p["n"]) + 1
		"post_bounty":
			if name == "bounty_posted":
				p["n"] = int(p["n"]) + 1
		"bounty_done":
			if name == "bounty_done":
				p["n"] = int(p["n"]) + 1
		"upgrade":
			if name == "upgraded" and _item_ok(o.get("tool", "any"), String(d.get("tool", ""))):
				p["n"] = int(p["n"]) + 1
		"order":
			if name == "order_done":
				p["n"] = int(p["n"]) + 1
		"event":
			if name == String(o["event"]):
				var m: Dictionary = o.get("match", {})
				for k in m:
					if not d.has(k) or str(d[k]) != str(m[k]):
						return
				p["n"] = int(p["n"]) + 1


static func _hours_ok(o: Dictionary) -> bool:
	if not o.has("hours"):
		return true
	var h: int = _g().minute / 60
	return h >= int(o["hours"][0]) and h < int(o["hours"][1])


# ---------- chapter flow ----------

## Start chapter n of a line (no gate check: callers check available()).
static func start(line: String, n: int, quiet := false) -> void:
	var ls := line_state(line)
	var c := chapter(line, n)
	ls["done"] = n - 1
	ls["active"] = n
	ls["prog"] = _new_prog(c)
	if not quiet:
		_g().toast.emit("New quest: %s" % c["title"])
	_g().changed.emit()
	_check()


## Look at every line: latch state objectives, start giver-less chapters, complete finished ones.
static func _check() -> void:
	if _busy:
		_again = true
		return
	_busy = true
	for _round in 6:
		_again = false
		for line in ORDER:
			var n := active(line)
			if n == 0:
				var av := available(line)
				if av != 0 and String(chapter(line, av).get("giver", "")) == "":
					start(line, av)
				continue
			var c := chapter(line, n)
			var prog := _prog(line)
			var objs: Array = c["objectives"]
			var all := true
			for i in objs.size():
				var o: Dictionary = objs[i]
				if STATE_TYPES.has(String(o["type"])) and not _blocked(objs, prog, i):
					prog[i]["n"] = maxi(int(prog[i]["n"]), _live(o))
				if not met(o, prog[i]):
					all = false
			if all:
				_complete(line)
		if not _again:
			break
	_busy = false


static func _give_rewards(r: Dictionary) -> void:
	var g := _g()
	if r.has("gold"):
		g.gold += int(r["gold"])
	for k in r.get("items", {}):
		var q := int(r["items"][k])
		if Fishing.FISH.has(k):
			g.fishing["bag"][k] = int(g.fishing["bag"].get(k, 0)) + q
		else:
			g.inv[k] = int(g.inv.get(k, 0)) + q
	var fr: Dictionary = r.get("friend", {})
	for who in fr:
		for id in (Cast.everyone() if who == "all" else [who]):
			g.befriend_id(id, int(fr[who]))
	for f in r.get("flags", []):
		var s := _story()
		if s:
			s.flags[String(f)] = true
	for id in r.get("unlock", []):
		Hooks.unlock(String(id))


## Finish the active chapter of a line: rewards, flags, memories, gossip, toast, events.
static func _complete(line: String) -> void:
	var g := _g()
	var ls := line_state(line)
	var n := int(ls["active"])
	var c := chapter(line, n)
	ls["done"] = n
	ls["active"] = 0
	ls["prog"] = []
	var s := _story()
	if s:
		s.flags[chapter_id(line, n)] = true
		for f in c.get("flags", []):
			s.flags[String(f)] = true
	var rem: Dictionary = c.get("remember", {})
	for who in rem:
		for id in (Cast.everyone() if who == "all" else [who]):
			g.remember_for(id, _fill(rem[who]), "quest")
	var gs: Dictionary = c.get("gossip", {})
	if gs.has("source"):
		Gossip.start(String(gs["source"]), _fill(gs["news"]), _fill(gs.get("news_you", "")))
	st()["queue"].append([line, n])
	_give_rewards(c.get("rewards", {}))
	g.toast.emit("Quest complete: %s" % c["title"])
	g.notify("chapter_done", {"line": line, "n": n})
	if n == (LINES[line]["chapters"] as Array).size():
		g.notify("line_done", {"line": line})
	g.changed.emit()


# ---------- hooks.gd ----------

static func attach(main: Node) -> void:
	_main = main
	_log_open = false
	_scene_open = false
	var t := Timer.new()
	t.name = "QuestTicker"
	t.wait_time = 0.4
	t.autostart = true
	t.timeout.connect(func(): _tick())
	main.add_child(t)
	_add_button(main)
	_check()


static func on_event(name: String, data: Dictionary) -> void:
	var s := st()
	match name:
		"area_entered":
			var f := Mine.floor_of(String(data.get("area", "")))
			if f > int(s["deepest"]):
				s["deepest"] = f
		"ate":
			s["ate_day"] = _g().day
		"approval_changed":
			s["approval"] = float(data.get("value", -1))
	for line in ORDER:
		var n := active(line)
		if n == 0:
			continue
		var objs: Array = chapter(line, n)["objectives"]
		var prog := _prog(line)
		for i in objs.size():
			if not _blocked(objs, prog, i) and not met(objs[i], prog[i]):
				_bump(objs[i], prog[i], name, data)
	_check()


## Story director facts: "quest.cook" = chapters done, so beats can check "quest.cook >= 2".
## (farm_story_world.gd merges every system's story_facts() into its snapshot.)
static func story_facts() -> Dictionary:
	var out := {}
	for line in ORDER:
		out["quest." + line] = done_count(line)
		out["quest_active." + line] = active(line)
	return out


## Extra choices in a villager's talk menu (Hooks.talk_choices): offers, hand-overs, questions.
static func talk_choices(who: String) -> Array:
	_check()
	var out := []
	for line in ORDER:
		var n := active(line)
		if n == 0:
			var av := available(line)
			if av != 0 and _giver_ok(String(chapter(line, av).get("giver", "")), who):
				out.append({"label": "Quest: %s" % chapter(line, av)["title"], "fn": func(): _offer(who, line, av)})
			continue
		var objs: Array = chapter(line, n)["objectives"]
		var prog := _prog(line)
		for i in objs.size():
			var o: Dictionary = objs[i]
			if met(o, prog[i]) or _blocked(objs, prog, i):
				continue
			var t := String(o["type"])
			var taker := String(o.get("or_give", "")) if t == "ship" else (who if t == "give" and _whos(o).has(who) else "")
			if taker == who and _have(o["item"]) > 0:
				out.append({"label": "Quest: %s" % o["text"], "fn": func(): _hand_over(who, line, i)})
			if t == "learn_fact" and String(o.get("kind", "")) == "want" and _whos(o).has(who) and not prog[i]["set"].has(who):
				out.append({"label": "Ask what %s wants" % Cast.display_name(who), "fn": func(): _ask_want(who, line, i)})
	return out


static func input(main: Node, event: InputEvent) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	if event.physical_keycode != KEY_J:
		return false
	return toggle_log()


static func debug_help() -> Array:
	return [["quests", "quest lines: chapter, objectives, progress"],
		["quest <line> <n>", "start chapter n of a line (cook, delver, smith, politician), gates ignored"],
		["qdone <line>", "finish the line's current chapter now, with its rewards"],
		["unlock <id>", "set a quest unlock (BUILD_PLAN ids); 'unlock all' sets every one"],
		["unlocks", "list quest unlocks"]]


static func debug_command(cmd: String, args) -> String:
	match cmd:
		"quests":
			var rows: PackedStringArray = []
			for line in ORDER:
				rows.append(_status_plain(line))
			rows.append("Unlocks: " + (", ".join(PackedStringArray(st()["unlocks"].keys())) if not st()["unlocks"].is_empty() else "none"))
			return "\n".join(rows)
		"quest":
			if args.size() < 2 or not LINES.has(String(args[0])) or not String(args[1]).is_valid_int():
				return "Usage: quest <%s> <1-5>" % "|".join(PackedStringArray(ORDER))
			var line := String(args[0])
			var n := int(args[1])
			if chapter(line, n).is_empty():
				return "No chapter %d in %s." % [n, line]
			start(line, n, true)
			return "Started %s chapter %d: %s.\n%s" % [line, n, chapter(line, n)["title"], _status_plain(line)] if active(line) == n \
				else "Started and finished %s chapter %d (its objectives were already met)." % [line, n]
		"qdone":
			if args.size() < 1 or not LINES.has(String(args[0])):
				return "Usage: qdone <%s>" % "|".join(PackedStringArray(ORDER))
			var line := String(args[0])
			var n := active(line)
			if n == 0:
				n = done_count(line) + 1
				if chapter(line, n).is_empty():
					return "%s is already finished." % line
				start(line, n, true)
				if active(line) != n:
					return "Finished %s chapter %d." % [line, n]
			_complete(line)
			_check()
			return "Finished %s chapter %d: %s." % [line, n, chapter(line, n)["title"]]
		"unlock":
			if args.size() < 1:
				return "Usage: unlock <id> (or 'unlock all'). Ids: " + ", ".join(PackedStringArray(all_unlocks()))
			var ids: Array = all_unlocks() if String(args[0]) == "all" else [String(args[0])]
			for id in ids:
				Hooks.unlock(id)
			var warn := "" if String(args[0]) == "all" or all_unlocks().has(String(args[0])) else " (not a BUILD_PLAN id)"
			return "Unlocked %s%s." % [", ".join(PackedStringArray(ids)), warn]
		"unlocks":
			var have: PackedStringArray = []
			for id in all_unlocks():
				have.append(("[x] " if Hooks.unlocked(id) else "[ ] ") + id)
			for id in st()["unlocks"]:
				if not all_unlocks().has(id):
					have.append("[x] " + String(id))
			return "\n".join(have)
	return ""


## Every unlock id the quest lines give, in line and chapter order.
static func all_unlocks() -> Array:
	var out := []
	for line in ORDER:
		for c in LINES[line]["chapters"]:
			for id in c.get("rewards", {}).get("unlock", []):
				out.append(String(id))
	return out


# ---------- dialogs ----------

static func _hud() -> Node:
	return _main.hud if _main != null and is_instance_valid(_main) else null


## Back to the villager's own talk menu, with a line from them.
static func _back(who: String, text: String) -> void:
	if _main == null or not is_instance_valid(_main):
		return
	if who == "juniper":
		_main._talk_menu(text)
	else:
		_main.folk._menu(who, text)


static func _offer(who: String, line: String, n: int) -> void:
	var c := chapter(line, n)
	var text := "%s\n\n[i]%s, chapter %d: %s[/i]" % [_fill(c["hook"]), LINES[line]["job"], n, c["title"]]
	_hud().show_dialog({"npc": true, "who": who, "text": text, "choices": [
		{"label": "I'll do it", "fn": func():
			if available(line) == n:
				start(line, n)
			_back(who, _fill(c.get("accept", "Wonderful. Come and find me when it's done.")))},
		{"label": "Not now", "esc": true, "fn": func(): _back(who, "No rush. The offer stands.")}]})


static func _hand_over(who: String, line: String, i: int) -> void:
	if active(line) == 0:
		return
	var o: Dictionary = chapter(line, active(line))["objectives"][i]
	var p: Dictionary = _prog(line)[i]
	var left := need(o) - progress(o, p)
	var taken := 0
	for k in _item_keys(o["item"]):
		while left > 0 and _g().count(k) > 0:
			_g().take_one(k)
			taken += 1
			left -= 1
	p["n"] = int(p["n"]) + taken
	var text := _fill(o.get("thanks", "Thank you. That's just what I needed."))
	if left > 0:
		text += " (%d more to go.)" % left
	_g().changed.emit()
	_check()
	_back(who, text)


static func _ask_want(who: String, line: String, i: int) -> void:
	var want: String = WANTS.get(who, "Oh, nothing much. A quiet week, maybe.")
	_g().remember_for(who, "%s asked what you really want, and you told them: %s" % [_g().PLAYER_NAME, want], "want")
	_g().notify("fact_learned", {"who": who, "kind": "want"})  # moves learn_fact here and tells social.gd
	_back(who, want)


## Show the next closing scene once nothing else is on screen.
static func _show_next_scene() -> void:
	var hud := _hud()
	var q: Array = st()["queue"]
	if hud == null or q.is_empty() or hud.is_open() or _g().over:
		return
	if _main.fishing_game != null and _main.fishing_game.active:
		return
	if _main.debug != null and _main.debug.is_open():
		return
	var line := String(q[0][0])
	var n := int(q[0][1])
	var c := chapter(line, n)
	if c.is_empty():
		q.pop_front()
		return
	var text := "%s\n\n[b]Reward:[/b] %s" % [_fill(c["done"]), c.get("reward_text", "")]
	if n == (LINES[line]["chapters"] as Array).size():
		text += "\n\n[b]%s quest line complete![/b]" % LINES[line]["job"]
	var ch := []
	for opt in c.get("choice", []):
		ch.append({"label": opt["label"], "fn": func():
			_give_rewards(opt.get("rewards", {}))
			_give_rewards({"flags": opt.get("flags", [])})
			_end_scene()
			_g().toast.emit(_fill(opt.get("text", "")))})
	if ch.is_empty():
		ch.append({"label": "Lovely", "esc": true, "fn": func(): _end_scene()})
	_scene_open = true
	hud.show_dialog({"title": "Quest complete: %s" % c["title"], "text": text, "center": true, "choices": ch})


static func _end_scene() -> void:
	var q: Array = st()["queue"]
	if not q.is_empty():
		q.pop_front()
	_scene_open = false
	_hud().close_dialog()


static func _tick() -> void:
	if _main == null or not is_instance_valid(_main) or _main.world == null:
		return
	_poll_visits()
	_check()
	if _log_open and not _hud().is_open():
		_log_open = false
	if _button != null and is_instance_valid(_button):
		_button.visible = _log_open or not _hud().is_open()  # out of the way of other dialogs
	_show_next_scene()


## Visit objectives: is the player standing in one of the spots?
static func _poll_visits() -> void:
	var area: String = _main.world.area
	var tile: Vector2i = _main.player.tile
	for line in ORDER:
		var n := active(line)
		if n == 0:
			continue
		var objs: Array = chapter(line, n)["objectives"]
		var prog := _prog(line)
		for i in objs.size():
			var o: Dictionary = objs[i]
			if String(o["type"]) != "visit" or _blocked(objs, prog, i) or not _hours_ok(o):
				continue
			for spot in o["spots"]:
				if Cast.SPOTS.has(spot):
					var b: Array = Cast.SPOTS[spot]["box"]
					if Cast.spot_area(spot) == area and tile.x >= b[0] and tile.x <= b[2] and tile.y >= b[1] and tile.y <= b[3]:
						_add_to_set(o, prog[i], spot)
				elif spot == area:
					_add_to_set(o, prog[i], spot)


# ---------- quest log (J) ----------

## A touch-friendly Quests button just under the top bar, on the left (the top bar itself is full).
static func _add_button(main: Node) -> void:
	var layer := CanvasLayer.new()
	layer.name = "QuestButton"
	main.add_child(layer)
	var b := Button.new()
	b.text = "Quests"
	b.tooltip_text = "Quest log (J)"
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(8, 50)
	b.custom_minimum_size = Vector2(80, 34)
	b.add_theme_font_size_override("font_size", 16)
	var theme = main.hud.get_child(0).theme if main.hud.get_child_count() > 0 else null
	if theme is Theme:
		b.theme = theme
	b.pressed.connect(func(): toggle_log())
	layer.add_child(b)
	_button = b


## J or the Quests button: open the log, or close it if it's open. Returns true if it did either.
static func toggle_log() -> bool:
	var hud := _hud()
	if hud == null:
		return false
	if hud.is_open():
		if _log_open:
			_log_open = false
			hud.close_dialog()
			return true
		return false
	if _g().over or (_main.fishing_game != null and _main.fishing_game.active):
		return false
	show_log()
	return true


static func is_log_open() -> bool:
	var hud := _hud()
	return _log_open and hud != null and hud.is_open()


static func show_log(line := "") -> void:
	_check()
	var ch := []
	var text := ""
	if line == "":
		var rows: PackedStringArray = []
		for l in ORDER:
			rows.append(_status_bb(l))
		text = "\n".join(rows)
		for l in ORDER:
			ch.append({"label": LINES[l]["job"], "fn": func(): show_log(l)})
	else:
		text = _detail_bb(line)
		ch.append({"label": "All quests", "fn": func(): show_log()})
	ch.append({"label": "Close", "esc": true, "fn": func():
		_log_open = false
		_hud().close_dialog()})
	_hud().show_dialog({"title": "Quest log" if line == "" else "%s: %s" % [LINES[line]["job"], LINES[line]["name"]],
		"text": text, "center": true, "choices": ch})
	_log_open = true


static func _giver_text(c: Dictionary) -> String:
	var g := String(c.get("giver", ""))
	if g == "":
		return "starts by itself"
	if g == "any":
		return "ask any villager"
	return "talk to %s" % Cast.display_name(g)


## One line's state for the overview.
static func _status_bb(line: String) -> String:
	var L: Dictionary = LINES[line]
	var done := done_count(line)
	var total := (L["chapters"] as Array).size()
	var head := "[b]%s[/b] - %s  (%d/%d)" % [L["job"], L["name"], done, total]
	var n := active(line)
	if n != 0:
		var c := chapter(line, n)
		var objs: Array = c["objectives"]
		var k := 0
		for i in objs.size():
			if met(objs[i], _prog(line)[i]):
				k += 1
		return "%s\n    Ch%d %s: %d/%d objectives done" % [head, n, c["title"], k, objs.size()]
	if done >= total:
		return "%s\n    [color=#3c7a3c]Finished. %s.[/color]" % [head, L["goal"]]
	var nx := done + 1
	var c2 := chapter(line, nx)
	var why := gate_problems(line, nx)
	if why.is_empty():
		return "%s\n    Ch%d %s: [color=#a0561c]ready, %s[/color]" % [head, nx, c2["title"], _giver_text(c2)]
	return "%s\n    [color=#8a7a66]Locked: %s[/color]" % [head, "; ".join(PackedStringArray(why))]


static func _detail_bb(line: String) -> String:
	var L: Dictionary = LINES[line]
	var rows: PackedStringArray = ["[i]Goal: %s. Lead skill: %s.[/i]" % [L["goal"], Skills.NAMES[L["lead"]]]]
	var chs: Array = L["chapters"]
	var done := done_count(line)
	var n := active(line)
	for i in chs.size():
		var c: Dictionary = chs[i]
		var num := i + 1
		if num <= done:
			rows.append("[color=#3c7a3c]Ch%d %s: done.[/color] %s" % [num, c["title"], c.get("reward_text", "")])
		elif num == n:
			rows.append("[b]Ch%d %s[/b] (%s)" % [num, c["title"], _giver_text(c)])
			var prog := _prog(line)
			for j in (c["objectives"] as Array).size():
				var o: Dictionary = c["objectives"][j]
				var ok := met(o, prog[j])
				var count := "" if need(o) <= 1 else "  %d/%d" % [progress(o, prog[j]), need(o)]
				rows.append(("    [color=#3c7a3c]- %s%s (done)[/color]" if ok else "    - %s%s") % [o["text"], count])
			rows.append("    Reward: %s" % c.get("reward_text", ""))
		elif num == done + 1:
			var why := gate_problems(line, num)
			rows.append("Ch%d %s: %s" % [num, c["title"], ("[color=#a0561c]ready, %s[/color]" % _giver_text(c)) if why.is_empty()
				else "[color=#8a7a66]locked: %s[/color]" % "; ".join(PackedStringArray(why))])
		else:
			var lv := int(c.get("gate", {}).get("level", 0))
			rows.append("[color=#8a7a66]Ch%d ???  (%s %d)[/color]" % [num, Skills.NAMES[L["lead"]], lv])
	return "\n".join(rows)


## Plain text status for the debug console.
static func _status_plain(line: String) -> String:
	var n := active(line)
	var head := "%s: %d/5 done" % [line, done_count(line)]
	if n == 0:
		var nx := done_count(line) + 1
		if chapter(line, nx).is_empty():
			return head + ", finished."
		var why := gate_problems(line, nx)
		return head + ", next ch%d %s: %s" % [nx, chapter(line, nx)["title"],
			("ready (%s)" % _giver_text(chapter(line, nx))) if why.is_empty() else "locked (%s)" % "; ".join(PackedStringArray(why))]
	var c := chapter(line, n)
	var rows: PackedStringArray = [head + ", active ch%d %s" % [n, c["title"]]]
	var prog := _prog(line)
	for j in (c["objectives"] as Array).size():
		var o: Dictionary = c["objectives"][j]
		rows.append("  [%s] %s %d/%d" % ["x" if met(o, prog[j]) else " ", o["text"], progress(o, prog[j]), need(o)])
	return "\n".join(rows)
