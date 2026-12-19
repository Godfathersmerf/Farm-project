## The Old Mine and breakable rocks: rules, loot and drawing for the forest and the 5 cave floors.
## Maps live in areas.gd ("forest", "cave1".."cave5"); ladders and the cave mouth are EXITS there.
## Monsters are monsters.gd.
##
## Rocks ("r") and ore rocks ("R") break with the pickaxe. State is Game.mine:
##   {"rocks": {"area:x,y": {"hits": n} or {"broken": nights until it comes back}}}
## Cave rocks all come back overnight (the mine "resets" every morning); rocks outside come back
## after OUTSIDE_REGROW nights.
class_name Mine
extends RefCounted

const PICK_ENERGY := 2       # energy per pickaxe swing
const OUTSIDE_REGROW := 3    # nights for a broken rock outside the mine to come back
const FLOORS := 5

## Things you can find (their names and prices are in Game.GOODS).
const ITEMS := ["stone", "copper", "iron", "amethyst", "fossil", "old_coin", "scrap", "jelly"]


## The area the world is showing (world.set_area keeps it up to date), for things like the rain.
static var here := ""


static func _g() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Game")


static func is_cave(area: String) -> bool:
	return area.begins_with("cave")


## 1..5 in the mine, 0 elsewhere.
static func floor_of(area: String) -> int:
	return int(area.substr(4)) if is_cave(area) else 0


static func key(area: String, c: Vector2i) -> String:
	return "%s:%d,%d" % [area, c.x, c.y]


static func new_state() -> Dictionary:
	return {"rocks": {}}


static func state_from(d) -> Dictionary:
	var s := new_state()
	if typeof(d) == TYPE_DICTIONARY and typeof(d.get("rocks")) == TYPE_DICTIONARY:
		for k in d["rocks"]:
			var r: Dictionary = d["rocks"][k]
			s["rocks"][k] = {"broken": int(r["broken"])} if r.has("broken") else {"hits": int(r.get("hits", 0))}
	return s


static func _rocks() -> Dictionary:
	var g := _g()
	if typeof(g.mine) != TYPE_DICTIONARY or not g.mine.has("rocks"):
		g.mine = new_state()
	return g.mine["rocks"]


static func is_broken(area: String, c: Vector2i) -> bool:
	var r = _rocks().get(key(area, c))
	return r != null and r.has("broken")


static func hits(area: String, c: Vector2i) -> int:
	var r = _rocks().get(key(area, c))
	return int(r.get("hits", 0)) if r != null else 0


## Swings a rock takes: 2 (3 from floor 3 down); ore rocks one more.
static func rock_hp(area: String, ch: String) -> int:
	var hp := 3 if floor_of(area) >= 3 else 2
	return hp + (1 if ch == "R" else 0)


## What a tile reads as once its rock is broken.
static func floor_char(area: String) -> String:
	return "," if is_cave(area) else "."


## One pickaxe swing at a rock. Returns {"broke": bool, "loot": {id: n}, "msg": String}.
static func swing(area: String, c: Vector2i, rng: RandomNumberGenerator = null) -> Dictionary:
	var out := {"broke": false, "loot": {}, "msg": ""}
	var ch := Areas.ground(area, c)
	if (ch != "r" and ch != "R") or is_broken(area, c):
		return out
	var g := _g()
	if not g.spend(PICK_ENERGY):
		return out
	var h := hits(area, c) + 1
	var need := Smithing.pick_hits(rock_hp(area, ch))  # upgraded pickaxe (smithing.gd)
	ExplorationSkill.gain(1, "mining")
	if h < need:
		_rocks()[key(area, c)] = {"hits": h}
		out["msg"] = "Clink! (%d more)" % (need - h)
		g.changed.emit()
		return out
	_rocks()[key(area, c)] = {"broken": 1 if is_cave(area) else OUTSIDE_REGROW}
	out["broke"] = true
	out["loot"] = loot(area, ch, rng)
	g.notify("rock_broken", {"area": area, "ore": ch == "R"})
	var names: PackedStringArray = []
	var rare := false
	for id in out["loot"]:
		give(id, out["loot"][id])
		names.append("%d %s" % [out["loot"][id], String(_g().GOODS[id]["name"]).to_lower()])
		rare = rare or ["amethyst", "fossil", "old_coin"].has(id)
	if rare:
		ExplorationSkill.gain(4, "rare find")
	out["msg"] = ("Crack! You got " + ", ".join(names) + ".") if not names.is_empty() else "Crack! Just dust."
	g.stats["rocks"] = int(g.stats.get("rocks", 0)) + 1
	g.changed.emit()
	return out


## What a broken rock gives. Ore rocks give ore (copper up top, iron from floor 3) and maybe
## an amethyst deep down; plain rocks give stone and sometimes a find. Outside: stone and junk.
static func loot(area: String, ch: String, rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var f := floor_of(area)
	var out := {}
	if ch == "R":
		var ore := "iron" if f >= 3 and r.randf() < 0.3 + 0.15 * f else "copper"
		out[ore] = r.randi_range(1, 2)
		if f >= 4 and r.randf() < 0.12:
			out["amethyst"] = 1
		return out
	out["stone"] = r.randi_range(1, 2)
	var roll := r.randf()
	if f == 0:
		if roll < 0.12:
			out["scrap"] = 1
		elif roll < 0.16:
			out["old_coin"] = 1
	else:
		if roll < 0.05 + 0.01 * f:
			out["fossil"] = 1
		elif roll < 0.12:
			out["old_coin"] = 1
		elif roll < 0.25:
			out["scrap"] = 1
	return out


static func give(id: String, n: int) -> void:
	var g := _g()
	g.inv[id] = int(g.inv.get(id, 0)) + n


static func bag_count() -> int:
	var n := 0
	for id in ITEMS:
		n += int(_g().inv.get(id, 0))
	return n


## Shipping bin: everything from the mine goes in. Returns how many.
static func ship_all() -> int:
	var g := _g()
	var n := 0
	for id in ITEMS:
		var q := int(g.inv.get(id, 0))
		if q > 0:
			g.bin[id] = int(g.bin.get(id, 0)) + q
			g.inv[id] = 0
			n += q
	return n


## Overnight: half-broken rocks heal, cave rocks come back, outside rocks count down.
static func overnight() -> void:
	var rocks := _rocks()
	for k in rocks.keys():
		var r: Dictionary = rocks[k]
		if not r.has("broken"):
			rocks.erase(k)
			continue
		r["broken"] = int(r["broken"]) - 1
		if int(r["broken"]) <= 0:
			rocks.erase(k)


## The player's pickaxe (or another tool) used on a rock tile. Returns a toast message.
static func use_on_rock(area: String, c: Vector2i, slot: Dictionary) -> String:
	if slot["id"] != "pick":
		var g := _g()
		var i := 0
		for s in g.SLOTS:
			i += 1
			if s["id"] == "pick":
				break
		return "A solid rock. Pick the pickaxe (%d) to break it." % i
	return String(swing(area, c)["msg"])


# ---------- drawing (called from world.gd's _draw) ----------

static var _tex := {}


static func _t(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://art/cave/%s.png" % name)
	return _tex[name]


## Ground image for a cave floor: dusty stone with a little noise. Walls are drawn on top.
static func paint_cave(area: String, cols: int, rows: int) -> Image:
	var T := 16
	var img := Image.create(cols * T, rows * T, false, Image.FORMAT_RGBA8)
	var f := floor_of(area)
	var base := Color("#6e6258").lerp(Color("#4e5466"), (f - 1) / 4.0)
	var nz := FastNoiseLite.new()
	nz.seed = 3 + f
	nz.frequency = 0.09
	for y in rows * T:
		for x in cols * T:
			var n := nz.get_noise_2d(x, y)
			var col := base.lightened(0.08) if n > 0.25 else (base.darkened(0.12) if n < -0.3 else base)
			if (x * 7 + y * 13) % 53 == 0:
				col = col.lightened(0.2)
			img.set_pixel(x, y, col)
	return img


## Draw walls, rocks, ore and ladders for the forest and the caves.
static func draw(w: Node2D, area: String, cols: int, rows: int) -> void:
	var T := 16
	var cave := is_cave(area)
	var wall := Color("#3a3036") if cave else Color("#6e675e")
	var top := Color("#5a4e52") if cave else Color("#8f877c")
	for r in rows:
		for c in cols:
			var at := Vector2i(c, r)
			var ch := Areas.ground(area, at)
			var p := Vector2(c * T, r * T)
			match ch:
				"#":
					w.draw_rect(Rect2(p, Vector2(T, T)), wall)
					if not cave:  # a rocky cliff: boulders piled up
						var h := (c * 73856093) ^ (r * 19349663)
						w.draw_texture(_t("rock"), p + Vector2(float(h % 5) - 2.0, float((h >> 3) % 3) - 3.0))
					if Areas.ground(area, at + Vector2i.DOWN) != "#":  # a lit lip where the wall meets the floor
						w.draw_rect(Rect2(p + Vector2(0, T - 4), Vector2(T, 4)), top)
						w.draw_rect(Rect2(p + Vector2(0, T), Vector2(T, 2)), Color(0, 0, 0, 0.25))
				"r", "R":
					if is_broken(area, at):
						continue
					if cave or ch == "R":
						w.draw_texture(_t("ore_rock" if ch == "R" else "rock"), p)
						if hits(area, at) > 0:
							w.draw_rect(Rect2(p + Vector2(5, 7), Vector2(6, 1)), Color(0.1, 0.08, 0.1))
				"L":
					w.draw_texture(_t("ladder_down"), p)
				"U":
					w.draw_texture(_t("ladder_up"), p)
