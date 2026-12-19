## The map areas ("sectors"): each is a text grid of ground tiles, plus placed objects
## (buildings, props) and exits to other areas. world.gd draws the current one and the
## camera follows the player around it. To add an area: add a grid to MAPS, its objects
## to OBJECTS, a name to NAMES, and a matching pair of EXITS (an "E" tile on each map).
class_name Areas
extends RefCounted

## Ground characters, every area:
##   . grass   t tree (border/wall)   d flowers   p dirt path   w water (fills the can)
##   E exit (walk onto it to change area)   u bush   r rock
## Farm only: h house  b shipping bin  s seed stall  x fence  f farmable field
## Town only: c cobblestone   q plaza paving   = bridge planks   g garden soil
## Forest and caves (see mine.gd): # rock wall   , cave floor   r rock / R ore rock (break with the pickaxe)
##   M cave mouth (exit)   U ladder up   L ladder down (both exits)
## Tiles covered by an object read as "o" (solid, usable).
const MAPS := {
	"farm": [
		"tttttttttttttttttttttttttttttttt",
		"t.hhhh....t.p.sss..............t",
		"t.hhhh..b.t.p.sss......tt....t.t",
		"t.hhhh....t.p..............tt..t",
		"t...........p..d......u........t",
		"t.xxxx.xxxx.p.............d..r.t",
		"t.xfffffffx.p...d..............t",
		"t.xfffffffx.pppppppppppppppppppE",
		"t.xfffffffx.p..................t",
		"t.xfffffffx.p..d.....d......u..t",
		"t.xfffffffx.p...wwwww....tt....t",
		"t.xxxxxxxxx.p..wwwwwww...t.....t",
		"t..d........p..wwwwwww......r..t",
		"t...r.......p..wwwwwww.........t",
		"t.tt........p...wwwww...d......t",
		"t........d..p..............tt..t",
		"t....t......p................t.t",
		"t.........u.p..tt.d.....u......t",
		"t.u.........p.........t........t",
		"t.....d.ppppppppp............t.t",
		"t.............d.....t..........t",
		"tttttttttttttttttttttttttttttttt",
	],
	"town": [
		"tttttttttttttttttttttttttttttttttttttttttttttttt",
		"t.......................E..............ww......t",
		"t.......................c..............ww......t",
		"t.......................c..............ww......t",
		"t.......................c..............ww......t",
		"t.......................c..............ww......t",
		"t.......................c..............ww......t",
		"t.......................c..............ww......t",
		"t.......................c..............ww......t",
		"t.......................c..............ww......t",
		"t.......................c..............ww......t",
		"t.........cccccccccccccccccccccccccccc.ww......t",
		"t.........cccccccccccccccccccccccccccc.ww......t",
		"t.........cc......qqqqqqqqqqqqqq.......ww......t",
		"t.........cc......qqqqqqqqqqqqqq.......ww......t",
		"t.........cc......qqqqqqqqqqqqqq.......ww......t",
		"tcccccccccccccccccqqqqqqqqqqqqqqccccccc==ccccc.t",
		"Ecccccccccccccccccqqqqqqqqqqqqqqccccccc==ccccc.t",
		"t.................qqqqqqqqqqqqqq.......ww......t",
		"t.................qqqqqqqqqqqqqq.......ww......t",
		"t.................qqqqqqqqqqqqqq.......ww.gggg.t",
		"t.................qqqqqqqqqqqqqq.......ww.gggg.t",
		"t.................qqqqqqqqqqqqqq.......ww.gggg.t",
		"t......................cccc............ww......t",
		"t......................cccc............ww......t",
		"t......................cccc............ww.gggg.t",
		"t......................cccc............ww.gggg.t",
		"t......................cccc............ww.gggg.t",
		"t......................cccc............ww......t",
		"t...........ccccccccccccccccccccccc....ww......t",
		"t...........ccccccccccccccccccccccc....ww......t",
		"t......................................ww......t",
		"t......................................ww......t",
		"tttttttttttttttttttttttttttttttttttttttttttttttt",
	],
	"forest": [
		"tttttttttttttttttttttttttttttttttttttttt",
		"tt...ttttttt.t#############...t.tt...t.t",
		"tt............#####...#####...........tt",
		"tt............#####.M.#####...........tt",
		"tt..u...............p.......d......r..tt",
		"t.....t.t..........pp....dd.........u.tt",
		"tt...ut.r..........pp.r...............tt",
		"ttud........d......pp..................t",
		"t.....u.r........t.pp..u.....u.......u.t",
		"tt..........d....t.pp..................t",
		"tt......t.........pp.pppppppppp.....r.tt",
		"t.....r....d.t..d.pp............d......t",
		"tt....tt...r......pp...d.....u.ttur....t",
		"t...u.........tt..pp....dr.......t..rr.t",
		"tt................pp.............t.rd.tt",
		"tt...t...pppppppppppp........d........tt",
		"tt...t.t...........pp.............d....t",
		"t.....wwww.........pp.d..tt...t......dtt",
		"t.r.wwwwwwwwr.d....pp.................tt",
		"t...wwwwwwww.......pp....t.t..t.t.....tt",
		"tt..wwwwwwww.......ppp................tt",
		"tt..wwwwwwww........pp.......uu.t.....tt",
		"tt....wwwwttt.......pp...u.............t",
		"tt......d...........pp..............t.tt",
		"t...................pp..d..........t.ttt",
		"tt.d......r....r.d..pp......d.........tt",
		"t..ttt.t..t..tt.ttt.pptt..t..t.t.tttt..t",
		"ttttttttttttttttttttEttttttttttttttttttt"
,
	],
	"cave1": [
		"##############################",
		"##############################",
		"##,,,#####,,r,#####,,,##,rr###",
		"##,U,,####,,,,r###,,,,,,,r,,##",
		"##,,,,####,,,,,r,,,,,,,r,,,,##",
		"##,,,,####,,,,,,,,R,R,,r,,,,##",
		"####,,####,r,,,R,rr,,,,,,,,,##",
		"####,,,##,r,,,,,R,,,,r,R,,,,##",
		"###r,,,#,,,,,#,,r,,,r,,,,,,,##",
		"##,,,r,,,,,,###,,rr,,r,,,,,r##",
		"##R,rr,,,,,r###,,,r,,,,,RRr,##",
		"#,,r,,r,,,,#####,,,R,,,,,,,,##",
		"#,,,,r,,,,,#####,,,,,,,,,r,,##",
		"##,,,,,,,,,#####,,,R,,,r,,,###",
		"##r,,,,r,rR#####,,,,,,,rr,####",
		"##,,,,,,,,,,,,,,,,,,,R,rr,,,##",
		"##,rR,,,,,r,,,,,,,,,,,,,,,L,##",
		"###,,r,,,######,,,r,,,,,,,,,##",
		"#######################,,,,,##",
		"##############################",
	],
	"cave2": [
		"################################",
		"###########R,,,###Rrr###########",
		"##,,,###,,R,,,,r,,,,,,#####,,,##",
		"##,U,rrr,R,,,,R,,,,,,#####,rr,,#",
		"##,,,,R,r,,,,,,,,rr,r###,,,,,,,#",
		"##,,,,,,r,,,,,,,,,,,###,,,,R,,##",
		"##,R,,,R,,,r,r,r,,,,,#,,,,r,,,##",
		"##,r,,rr,r,,,,,,,,,,,R,,,rr,,###",
		"##,,,,,#,,,,,,,,,,,,,,,R,R,,####",
		"##,,,,##r,,,,,,r,R,,,,r,,,,#####",
		"##,,r,##,,,R,,,,R,,,,,,,,r######",
		"##,,,,,###,,r,,,,,r,r,,#########",
		"##,r,,R,###,,,,,r,,,,,##########",
		"#,,,,,,,,,,r,,,,,,,,,,,##,,,,###",
		"#,,,,,R,,,,,,,,,,r,,,,r,,,r,,r##",
		"#,,,r,,,r,,,,,R,rrr,,,,,,,,,,,##",
		"##,,,,,,,,,Rr,r,,,,,,,,r,rr,,,##",
		"###,,,,R,,,,R,,####,,,,,,,,,,,##",
		"###,r,,,,r,R,,,###,,R,,,,,,,L,##",
		"###R,,,,,,r,,R,###r,,r,,,R,,,,##",
		"############,,#####r,,#####,,,##",
		"################################",
	],
	"cave3": [
		"##################################",
		"#######################,,,,,######",
		"##,,,##,,,#########,,,,,,r,,,r,###",
		"##,U,#,,,,,#######,,,,,,,,R,,,,,##",
		"##,,,#,,,,,#####,,,,,,,,,,,,,,,,##",
		"##,,,,,,,,,,###,,RrR,,,#,,,,,,,,##",
		"###,,R,r,RRR###,r,,,,,###r,,,,,###",
		"####,,r,R,,,####R,,,,,###,,,,,####",
		"####,R,,,,,######,,,,,r##,,,r,####",
		"####,,r,,,,#######R,,,,,,,R,,,####",
		"###,rr,,r,,,######,,r,,r,,,,,,####",
		"##,,,,,,,,,r,,,###,,,r,,r,,,R,r###",
		"##,,R,,r,,,R,,,,,R,,,Rr,,,R,,,,,##",
		"#,,,,,,r,,,,,,,,,r,R,,,,,,,,,RR,##",
		"#r,r,,,,,,,,,,,,,,,,R,r,,,,,,r,,##",
		"##rR,,R,,,,,,,R,,,,,r,r,,,,,,,r###",
		"###,R,,,,,###,,,R,,,r,,,,,,,r,####",
		"###,,,R,R####r,,,rR,,,,,,,,,,,,,##",
		"###,,,,r#####,,,,,,r,,,,,,,R,,L,##",
		"###r,,,#######,,,,,,,r,,,,r,,,,,##",
		"####,,#######################,,,##",
		"##################################",
	],
	"cave4": [
		"####################################",
		"######,,############################",
		"##,,,,,r,r,,,#####,,################",
		"##,U,R,,,,,,,,###,,,,###############",
		"##,,,,,,R,,rr,###,,,,,##############",
		"##,,,,#,,,,,,#####,,,,##############",
		"#,,,,,##,,,#######,rr,##############",
		"#,,,,,##,R#######,,,,,##############",
		"#,r#R,#r,r#######,,,,,,#############",
		"#R,#,,,,,,#######R,,,,R,############",
		"#,,#,RR,,r,######,,R,r,,############",
		"##R,,,,R,,,,#####RR,,,r#############",
		"###,,,,,,,,,,,##,r,,,,,#############",
		"###,R,,,,,,,R,,R,,,,,,,,############",
		"####r,R,r,,r,,,,R,,,,,,,,,##########",
		"####,,,,,,,,Rr,,,,,,,,,,,,,#########",
		"####,r,,,,,,r,,,,r,r,,,,,,R#########",
		"####,,,,,,r,,,R,,,,,,,,,,,##########",
		"####,,,,,,,,,r,R,,,,R,,r,,##########",
		"###,,,,,,,,R,,,,,,r,,,,r,,,##,,,####",
		"###,L,,,,,r,,r,,R,,,,,r,,,,,,R,,####",
		"###,,,,#########,,,,R,,,,,,,,#######",
		"###,,,###########,,#######,,########",
		"####################################",
	],
	"cave5": [
		"######################################",
		"###,,,##############RRr,#####,,R,,####",
		"##,,,,rR,,,########R,,R,,,,,,,,,,,,###",
		"##,U,,,,r,,r######,,,,,,,,,,R,,,,,,###",
		"##,,,,,,,r,,,####,,,,r,R,,R,,,,R,,,###",
		"##,,,,,,,,,,,####,,,,,,,r,,,,,r,,,####",
		"##r,,,,,,R,,,,,###r,,,R,,,,,,,,,,r####",
		"#,,,,,,,,rR,,,,,#######,r,,,,,,,R#####",
		"#,,,r,,,,,,,,,,,#######,,Rr,,,,rr#####",
		"#,,,,,,,,,,,,,R,,RR,R##,,,R,,,,r,,####",
		"##,,R,,,,,,,RRr,,,,,,RR,,,,,,,,,,,,###",
		"##,,,R,Rr##R,,,,,,,,,,,,,,,,,,##,,,,##",
		"##,,,,,R####,,,,,,,,r,,R,,,,,####R,,##",
		"##,,R,R#####,R,R##,,,,,#,,,,,#########",
		"#,,,,,,####,R,,,###,,,,,,,,,,r########",
		"#,R,R,#####,r,Rr##,,,R,r,,,,R,,#######",
		"##,,,,######,r,,,,,,,,,##,R,,RR#######",
		"###,,,#######,,,,,R,,,R,#,,,,,,#######",
		"###r,,,#######R,,,,,R,,,,,,,,R########",
		"##,,,,,#########,,,,,,R,R,,R,,###,,,##",
		"##,,,,,##########,,,,,,,,,,,,R,R,,,,##",
		"###,,R############,,,,######Rr,,,,,,##",
		"#################################,,,##",
		"######################################",
	],
	"debug": [
		"tttttttttttttttttttttttttt",
		"t........................t",
		"t........................t",
		"t........................t",
		"t........................t",
		"t........................t",
		"t.......qqqqqqqqqq.......t",
		"t.......qqqqqqqqqq.......t",
		"t.......qqqqqqqqqq.......t",
		"t.......qqqqqqqqqq.......t",
		"t.......qqqqqqqqqq.......t",
		"t........................t",
		"t.www....................t",
		"t.www....................t",
		"t........................t",
		"tttttttttttttttttttttttttt",
	],
}

const NAMES := {"farm": "Your farm", "town": "Willowbrook Square", "forest": "Whisperwood Forest",
	"cave1": "Old Mine, floor 1", "cave2": "Old Mine, floor 2", "cave3": "Old Mine, floor 3",
	"cave4": "Old Mine, floor 4", "cave5": "Old Mine, floor 5",
	"debug": "Debug room"}

## Walking onto an exit tile takes you to [area, arrival tile, facing].
const EXITS := {
	"farm": {Vector2i(31, 7): ["town", Vector2i(1, 17), "right"]},
	"town": {Vector2i(0, 17): ["farm", Vector2i(30, 7), "left"], Vector2i(24, 1): ["forest", Vector2i(20, 25), "up"]},
	"forest": {Vector2i(20, 27): ["town", Vector2i(24, 3), "down"], Vector2i(20, 3): ["cave1", Vector2i(3, 4), "down"]},
	"cave1": {Vector2i(3, 3): ["forest", Vector2i(20, 4), "down"], Vector2i(26, 16): ["cave2", Vector2i(3, 4), "down"]},
	"cave2": {Vector2i(3, 3): ["cave1", Vector2i(26, 17), "down"], Vector2i(28, 18): ["cave3", Vector2i(3, 4), "down"]},
	"cave3": {Vector2i(3, 3): ["cave2", Vector2i(28, 19), "down"], Vector2i(30, 18): ["cave4", Vector2i(3, 4), "down"]},
	"cave4": {Vector2i(3, 3): ["cave3", Vector2i(30, 19), "down"], Vector2i(4, 20): ["cave5", Vector2i(3, 4), "down"]},
	"cave5": {Vector2i(3, 3): ["cave4", Vector2i(4, 21), "down"]},
	"debug": {},  # no exits: F9 or the travel sign (debug_tools.gd)
}

## Object kinds. file: image in res://art/town/. fw x fh: the tiles it stands on (all solid,
## unless "solid" lists which ones). frames: animation frames side by side.
## label: what using it says. use: a special action (water, board, bench, trail).
const KINDS := {
	"bakery": {"file": "bakery.png", "fw": 5, "fh": 4, "label": "Mira's Bakery"},
	"store": {"file": "general_store.png", "fw": 6, "fh": 4, "label": "Hollis General Store"},
	"post": {"file": "post_office.png", "fw": 5, "fh": 4, "label": "Willowbrook Post Office"},
	"house_a": {"file": "house_a.png", "fw": 4, "fh": 4, "label": "A cozy blue cottage"},
	"house_b": {"file": "house_b.png", "fw": 4, "fh": 4, "label": "A brick cottage"},
	"fountain": {"file": "fountain.png", "fw": 3, "fh": 3, "frames": 2, "use": "water", "label": "The town fountain"},
	"well": {"file": "well.png", "fw": 2, "fh": 2, "use": "water", "label": "The old well"},
	"market": {"file": "market_stall.png", "fw": 3, "fh": 2, "label": "Mira's bread cart. She sells here from 11 to 4."},
	"board": {"file": "notice_board.png", "fw": 2, "fh": 2, "use": "board", "system": "bounties", "label": "Town notice board"},
	"lamp": {"file": "lamp.png", "fw": 1, "fh": 1, "label": "A street lamp."},
	"bench": {"file": "bench.png", "fw": 2, "fh": 1, "use": "bench", "label": "A bench"},
	"crates": {"file": "crates.png", "fw": 1, "fh": 1, "label": "Crates of apples for the store."},
	"barrel": {"file": "barrel.png", "fw": 1, "fh": 1, "label": "A rain barrel."},
	"flowerbed": {"file": "flowerbed.png", "fw": 1, "fh": 1, "label": "Someone tends these flowers every morning."},
	"tree": {"file": "tree_big.png", "fw": 2, "fh": 1, "label": "A big old oak."},
	"pine": {"file": "tree_pine.png", "fw": 1, "fh": 1, "label": "A pine tree."},
	"arch": {"file": "arch.png", "fw": 3, "fh": 2, "solid": [Vector2i(0, 1), Vector2i(2, 1)], "label": "Forest trail"},
	"sign": {"file": "../props/sign.png", "fw": 1, "fh": 1, "label": "North: Whisperwood Forest and the Old Mine. Mind the slimes."},
	"mouth": {"file": "../cave/mouth.png", "fw": 3, "fh": 2, "label": "The Old Mine",
		"solid": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(2, 1)]},
	"signpost": {"file": "../props/sign.png", "fw": 1, "fh": 1, "label": "East: Willowbrook Square. West: the farm."},
	"hedge": {"file": "hedge.png", "fw": 1, "fh": 1, "frames": 4, "label": "A neat hedge."},
	"dummy": {"file": "dummy.png", "fw": 1, "fh": 1, "frames": 2, "use": "dummy", "label": "Grandpa's old training dummy"},
	# Smithing (smithing.gd): the old town forge. Frames: 0 cold, 1-2 lit (smithing_view.gd picks the frame).
	"forge": {"file": "../smithing/forge.png", "fw": 3, "fh": 2, "frames": 3, "system": "smithing", "label": "The old forge"},
	# Debug room stations (debug_tools.gd, debug builds only). They reuse town art.
	"dbg_skills": {"file": "fountain.png", "fw": 3, "fh": 3, "frames": 2, "use": "debug", "station": "skills", "label": "Skill fountain"},
	"dbg_perks": {"file": "well.png", "fw": 2, "fh": 2, "use": "debug", "station": "perks", "label": "Perk well"},
	"dbg_items": {"file": "market_stall.png", "fw": 3, "fh": 2, "use": "debug", "station": "items", "label": "Supply crates"},
	"dbg_crates": {"file": "crates.png", "fw": 1, "fh": 1, "use": "debug", "station": "items", "label": "Supply crates"},
	"dbg_time": {"file": "lamp.png", "fw": 1, "fh": 1, "use": "debug", "station": "time", "label": "Clock lamp"},
	"dbg_people": {"file": "bench.png", "fw": 2, "fh": 1, "use": "debug", "station": "people", "label": "Friendship bench"},
	"dbg_story": {"file": "notice_board.png", "fw": 2, "fh": 2, "use": "debug", "station": "story", "label": "Story board"},
	"dbg_monsters": {"file": "barrel.png", "fw": 1, "fh": 1, "use": "debug", "station": "monsters", "label": "Monster barrel"},
	"dbg_rest": {"file": "flowerbed.png", "fw": 1, "fh": 1, "use": "debug", "station": "rest", "label": "Rest flowers"},
	"dbg_travel": {"file": "../props/sign.png", "fw": 1, "fh": 1, "use": "debug", "station": "travel", "label": "Travel sign"},
	"dbg_note": {"file": "../props/sign.png", "fw": 1, "fh": 1, "label": "Debug room. Press ` (or F1) for the console; type help. F9 goes back."},
}

## [kind, x, y] (top-left tile of what it stands on). Hedges add a frame: 0 middle, 1 left end, 2 right end.
const OBJECTS := {
	"forest": [["mouth", 19, 2]],
	"cave1": [], "cave2": [], "cave3": [], "cave4": [], "cave5": [],
	"debug": [
		["dbg_time", 3, 2], ["dbg_perks", 6, 2], ["dbg_skills", 11, 1], ["dbg_items", 17, 2], ["dbg_crates", 21, 3],
		["dbg_people", 3, 8], ["dbg_story", 21, 7], ["dbg_note", 13, 5],
		["dbg_rest", 6, 12], ["dbg_monsters", 17, 12], ["dummy", 14, 12, 0], ["dbg_travel", 22, 12],
	],
	"farm": [["signpost", 30, 6], ["dummy", 7, 16, 0]],
	"town": [
		["bakery", 12, 7], ["store", 17, 7], ["post", 27, 7],
		["house_a", 13, 25], ["house_b", 18, 25], ["house_a", 28, 25],
		["fountain", 23, 16], ["market", 19, 13], ["board", 33, 9], ["well", 42, 13],
		["arch", 23, 2], ["sign", 22, 3], ["signpost", 2, 15], ["forge", 5, 19, 0],
		["lamp", 17, 13], ["lamp", 32, 13], ["lamp", 17, 22], ["lamp", 32, 22], ["lamp", 9, 15], ["lamp", 41, 15],
		["bench", 19, 21], ["bench", 28, 21], ["bench", 33, 19],
		["crates", 23, 10], ["barrel", 26, 10], ["barrel", 11, 10],
		["flowerbed", 18, 13], ["flowerbed", 31, 13], ["flowerbed", 18, 22], ["flowerbed", 31, 22],
		["flowerbed", 12, 28], ["flowerbed", 22, 28], ["flowerbed", 27, 28],
		["tree", 3, 3], ["tree", 6, 8], ["tree", 14, 3], ["tree", 31, 3], ["tree", 35, 5], ["tree", 44, 5],
		["tree", 3, 22], ["tree", 7, 27], ["tree", 35, 24], ["tree", 43, 30], ["tree", 5, 12], ["tree", 36, 13],
		["pine", 2, 8], ["pine", 8, 4], ["pine", 20, 3], ["pine", 29, 4], ["pine", 4, 30], ["pine", 9, 20],
		["pine", 37, 29], ["pine", 45, 10], ["pine", 14, 21],
		["hedge", 12, 31, 1], ["hedge", 13, 31, 0], ["hedge", 14, 31, 0], ["hedge", 15, 31, 0], ["hedge", 16, 31, 2],
		["hedge", 28, 31, 1], ["hedge", 29, 31, 0], ["hedge", 30, 31, 0], ["hedge", 31, 31, 0], ["hedge", 32, 31, 2],
	],
}

static var _cover := {}  # area -> {Vector2i: index into OBJECTS[area]}


static func size_of(area: String) -> Vector2i:
	var m: Array = MAPS[area]
	return Vector2i(String(m[0]).length(), m.size())


static func ground(area: String, c: Vector2i) -> String:
	var s := size_of(area)
	if c.x < 0 or c.y < 0 or c.x >= s.x or c.y >= s.y:
		return "t"
	return MAPS[area][c.y][c.x]


static func tile(area: String, c: Vector2i) -> String:
	if covers(area).has(c):
		return "o"
	return ground(area, c)


## Tiles the objects block, worked out once per area.
static func covers(area: String) -> Dictionary:
	if not _cover.has(area):
		var d := {}
		var objs: Array = OBJECTS[area]
		for i in objs.size():
			var o: Array = objs[i]
			var k: Dictionary = KINDS[o[0]]
			if k.has("solid"):
				for s in k["solid"]:
					d[Vector2i(o[1], o[2]) + s] = i
			else:
				for y in k["fh"]:
					for x in k["fw"]:
						d[Vector2i(o[1] + x, o[2] + y)] = i
		_cover[area] = d
	return _cover[area]


## The object on this tile: its KINDS entry plus "kind" and "at", or {}.
static func object_at(area: String, c: Vector2i) -> Dictionary:
	var cv := covers(area)
	if not cv.has(c):
		return {}
	var o: Array = OBJECTS[area][cv[c]]
	var out: Dictionary = KINDS[o[0]].duplicate()
	out["kind"] = o[0]
	out["at"] = Vector2i(o[1], o[2])
	return out


## [area, arrival tile, facing] if c is an exit tile, else [].
static func exit_at(area: String, c: Vector2i) -> Array:
	return EXITS[area].get(c, [])


## The exit tile in `area` that leads to `to` (villagers walk to it to change area).
static func exit_to(area: String, to: String) -> Vector2i:
	for c in EXITS[area]:
		if EXITS[area][c][0] == to:
			return c
	return Vector2i(-1, -1)
