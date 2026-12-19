## Wood chopping: the rules for trees, stumps and regrowth. State lives in Game.trees,
## so it saves with everything else. main.gd calls chop() when you use the axe on a tree,
## and Game.end_day() calls overnight().
##
## Which trees: any tree tile ("t" in areas.gd) that is not on the outer edge of its area.
## The edge rows are the map's wall, so you can never chop your way off the map.
##
## Game.trees: "area:x,y" -> {"hits": swings taken so far} for a tree being chopped, or
##             {"stump": nights until it grows back} for a felled tree.
class_name Wood
extends RefCounted

const SWINGS := 3        # axe swings to fell a tree
const ENERGY := 3        # energy per swing
const YIELD := 4         # wood from one tree
const REGROW_DAYS := 5   # nights a stump takes to grow back into a tree


static func key(area: String, c: Vector2i) -> String:
	return "%s:%d,%d" % [area, c.x, c.y]


## A tree you could chop (standing or a stump): a "t" tile inside the area's edge.
static func choppable(area: String, c: Vector2i) -> bool:
	var s := Areas.size_of(area)
	if c.x < 1 or c.y < 1 or c.x > s.x - 2 or c.y > s.y - 2:
		return false
	return Areas.ground(area, c) == "t"


static func is_stump(area: String, c: Vector2i) -> bool:
	var t = Game.trees.get(key(area, c))
	return t != null and t.has("stump")


## Swings already taken at a standing tree today (0 if untouched).
static func hits(area: String, c: Vector2i) -> int:
	var t = Game.trees.get(key(area, c))
	return int(t.get("hits", 0)) if t != null else 0


## One swing of the axe at c. Returns {"felled": bool, "wood": int, "msg": String};
## msg is what to tell the player ("" = nothing to say).
static func chop(area: String, c: Vector2i) -> Dictionary:
	var out := {"felled": false, "wood": 0, "msg": ""}
	if not choppable(area, c):
		return out
	var k := key(area, c)
	if is_stump(area, c):
		var n: int = Game.trees[k]["stump"]
		out["msg"] = "Just a stump. A new tree will grow here in %d day%s." % [n, "" if n == 1 else "s"]
		return out
	# Exploration perks (skills/exploration.gd) can make swings cheaper, fewer, and trees richer.
	if not Game.spend(ExplorationSkill.chop_energy(ENERGY)):
		return out
	var h := hits(area, c) + 1
	var swings := Smithing.axe_swings(ExplorationSkill.chop_swings(SWINGS))  # upgraded axe (smithing.gd)
	ExplorationSkill.on_swing(h >= swings)
	if h < swings:
		Game.trees[k] = {"hits": h}
		out["msg"] = "Thunk! (%d more swing%s)" % [swings - h, "" if swings - h == 1 else "s"]
		Game.changed.emit()
		return out
	var got := ExplorationSkill.wood_yield(YIELD)
	var regrow := ExplorationSkill.regrow_days(REGROW_DAYS)
	Game.trees[k] = {"stump": regrow}
	Game.inv["wood"] = int(Game.inv.get("wood", 0)) + got
	Game.stats["felled"] = int(Game.stats.get("felled", 0)) + 1
	out["felled"] = true
	Game.notify("tree_felled", {"area": area})
	out["wood"] = got
	out["msg"] = "Timber! You got %d wood. The stump will grow back in %d days." % [got, regrow]
	var drop := ExplorationSkill.tree_drop()
	if drop != "":
		out["msg"] += " " + drop
	if int(Game.stats["felled"]) == 1:
		Game.remember_for("bram", "%s chopped down their first tree on the old farm. You hope they're stacking the wood properly." % Game.PLAYER_NAME, "firsttree")
	Game.changed.emit()
	return out


## Called once a night: stumps count down and grow back; half-chopped trees heal.
static func overnight() -> int:
	var regrown := 0
	for k in Game.trees.keys():
		var t: Dictionary = Game.trees[k]
		if not t.has("stump"):
			Game.trees.erase(k)
			continue
		t["stump"] = int(t["stump"]) - 1
		if t["stump"] <= 0:
			Game.trees.erase(k)
			regrown += 1
	return regrown
