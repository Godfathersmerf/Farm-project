## Draws the current map area (see areas.gd: the farm, Willowbrook Square) and answers
## "what is at this tile?". The farm's house, stall, trees, fence and pond are still simple
## shapes; the town uses the art in res://art/town/. Objects that you can walk behind
## (buildings, trees, lamps) are y-sorted sprites in `props_parent`, next to the walkers.
extends Node2D

const T := 16
const SOLID := "thbwsxoruk#R"  # k = tree stump (see wood.gd); # cave wall, R ore rock (mine.gd)
const ACTABLE := "fhbsworR"
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var npc_tile := Vector2i(-99, -99)
## Tiles taken by the other villagers (set every frame by townsfolk.gd).
var blockers := {}
var facing_tile := Vector2i(-1, -1)
var show_facing := true
var _t := 0.0
var tex := {}
var area := "farm"
var cols := 0
var rows := 0
## Where the y-sorted object sprites go (main.gd sets this to its y-sorted entities node).
var props_parent: Node2D
var _props: Array[Sprite2D] = []
var _anim: Array[Sprite2D] = []
## The ground (grass, paths, paving, water) is painted once per area and season into one
## image with soft, wobbly edges between them, then drawn as a single sprite.
var _ground: Sprite2D
var _ground_key := ""
var _cls_cache := {}
var _ground_cache := {}  # "area/season" -> ImageTexture
var _cls: Array = []  # [row][col] ground class for blending, see _class_of

## Tint patches over the grass (bigger than a tile, so the grass doesn't look like a grid).
## Grass pixels are marked with alpha 254 when the ground is painted.
const GROUND_SHADER := """
shader_type canvas_item;
uniform sampler2D patches : filter_nearest, repeat_enable;
uniform vec2 map_px;
uniform float strength = 1.0;  // lower on snow
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a > 0.99 && c.a < 0.999) {
		vec2 p = floor(UV * map_px);
		float n = texture(patches, (p + 0.5) / 256.0).r;
		if (n < 0.36) {
			c.rgb *= mix(vec3(1.0), vec3(0.9, 0.93, 0.92), strength);
		} else if (n > 0.66) {
			c.rgb = mix(c.rgb, c.rgb * 1.06 + vec3(0.03, 0.025, -0.01), strength);
		}
	}
	COLOR = vec4(c.rgb, 1.0);
}
"""


func _ready() -> void:
	var files := {"tiles": "tiles/tileset.png", "bin": "props/shipping_bin.png", "flowers": "props/flowers.png",
		"rock": "props/rock.png", "bush": "props/bush.png", "stump": "props/stump.png", "town": "town/town_tiles.png", "pine": "town/tree_pine.png",
		"grass_seasons": "tiles/grass_seasons.png", "withered": "crops/withered.png"}
	for c in Game.CROPS:
		files[c + "_stages"] = "crops/%s_stages.png" % c
	for k in files:
		tex[k] = load("res://art/" + files[k])
	_ground = Sprite2D.new()
	_ground.centered = false
	_ground.z_index = -1  # under everything world.gd draws itself
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = GROUND_SHADER
	var nz := FastNoiseLite.new()
	nz.seed = 7
	nz.frequency = 0.035
	nz.fractal_octaves = 2
	mat.set_shader_parameter("patches", ImageTexture.create_from_image(nz.get_seamless_image(256, 256)))
	_ground.material = mat
	add_child(_ground)
	if cols == 0:
		set_area(area)


## Switch the map that is drawn and walked on. Rebuilds the object sprites.
func set_area(a: String) -> void:
	area = a
	Mine.here = a
	var s := Areas.size_of(a)
	cols = s.x
	rows = s.y
	for p in _props:
		p.queue_free()
	_props.clear()
	_anim.clear()
	_refresh_ground()
	if props_parent == null:
		return
	for o in Areas.OBJECTS[a]:
		var k: Dictionary = Areas.KINDS[o[0]]
		var sp := Sprite2D.new()
		sp.texture = load("res://art/town/" + k["file"])
		sp.centered = false
		var frames: int = k.get("frames", 1)
		sp.hframes = frames
		if o.size() > 3:
			sp.frame = o[3]
		elif frames > 1:
			_anim.append(sp)
		# Sorted like a walker standing on the object's bottom row, so the player
		# walks behind a canopy or roof and in front of the base.
		var bottom: int = o[2] + k["fh"]
		sp.position = Vector2(o[1] * T, (bottom - 1) * T - 8)
		var h: int = sp.texture.get_height()
		sp.offset = Vector2(0, bottom * T - h - sp.position.y)
		props_parent.add_child(sp)
		_props.append(sp)


## Shake the object whose top-left tile is `at` (the training dummy when bonked).
func wobble_object(at: Vector2i) -> void:
	var objs: Array = Areas.OBJECTS[area]
	for i in mini(objs.size(), _props.size()):
		if Vector2i(objs[i][1], objs[i][2]) != at:
			continue
		var sp := _props[i]
		if sp.hframes > 1:
			sp.frame = 1
		var tw := sp.create_tween()
		tw.tween_property(sp, "skew", 0.25, 0.06)
		tw.tween_property(sp, "skew", -0.15, 0.1)
		tw.tween_property(sp, "skew", 0.0, 0.12)
		tw.tween_callback(func(): sp.frame = 0)
		return


## Size of the current area in world pixels (before the 3x scale).
func pixel_size() -> Vector2:
	return Vector2(cols * T, rows * T)


func object_at(c: Vector2i) -> Dictionary:
	return Areas.object_at(area, c)


func tile_in(a: String, c: Vector2i) -> String:
	if Wood.is_stump(a, c):
		return "k"
	if Mine.is_broken(a, c):  # a broken rock is bare ground until it comes back
		return Mine.floor_char(a)
	return Areas.tile(a, c)


func _process(delta: float) -> void:
	_t += delta
	var f := int(_t / 0.3) % 2
	for sp in _anim:
		sp.frame = f
	_refresh_ground()
	queue_redraw()


## What's on a tile right now. Same as Areas.tile, except a felled tree reads "k" (stump).
func tile(c: Vector2i) -> String:
	return tile_in(area, c)


func is_solid(c: Vector2i) -> bool:
	return SOLID.contains(tile(c))


func is_blocked(c: Vector2i) -> bool:
	return is_solid(c) or c == npc_tile or blockers.has(c)


func is_actable(c: Vector2i) -> bool:
	return ACTABLE.contains(tile(c)) or c == npc_tile or blockers.has(c) or Wood.choppable(area, c)


## Breadth-first search for tap-to-walk. With adjacent=true it stops next to the goal.
func find_path(from: Vector2i, goal: Vector2i, adjacent: bool) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not adjacent and is_blocked(goal):
		return out
	var prev := {from: from}
	var q: Array[Vector2i] = [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		var done := (absi(c.x - goal.x) + absi(c.y - goal.y) == 1) if adjacent else c == goal
		if done:
			while c != from:
				out.push_front(c)
				c = prev[c]
			return out
		for d in DIRS:
			var n := c + d
			if not prev.has(n) and not is_blocked(n):
				prev[n] = c
				q.append(n)
	return out


# ---------- drawing ----------

func _h(c: int, r: int) -> int:
	return absi(((c + 7) * 73856093) ^ ((r + 3) * 19349663)) & 0x7fffffff


func _r(x: float, y: float, w: float, h: float, col: String) -> void:
	draw_rect(Rect2(x, y, w, h), Color(col))


func _tile_tex(i: int, x: int, y: int) -> void:
	draw_texture_rect_region(tex["tiles"], Rect2(x, y, T, T), Rect2(i * T, 0, T, T))


## Grass for the current season: variant i (0-2) from grass_seasons.png (spring, summer, fall, winter).
func _grass_tex(i: int, x: int, y: int) -> void:
	var si: int = Game.SEASONS.find(Game.season())
	draw_texture_rect_region(tex["grass_seasons"], Rect2(x, y, T, T), Rect2((si * 3 + i) * T, 0, T, T))


func _town_tex(i: int, x: int, y: int) -> void:
	draw_texture_rect_region(tex["town"], Rect2(x, y, T, T), Rect2(i * T, 0, T, T))


func _draw() -> void:
	for r in rows:
		for c in cols:
			if ".twfdrux".contains(Areas.ground(area, Vector2i(c, r))) and not Mine.is_cave(area):
				_draw_ground(c, r)
	Mine.draw(self, area, cols, rows)  # walls, ore, ladders (forest and caves)
	if area == "farm":
		_draw_buildings()
	for r in rows:
		for c in cols:
			if Areas.ground(area, Vector2i(c, r)) == "t":
				if Wood.is_stump(area, Vector2i(c, r)):
					draw_texture(tex["stump"], Vector2(c * T, r * T))
				elif area == "farm":
					_draw_tree(c, r)
				else:  # nudged a little so the border isn't a ruler-straight row
					var h := _h(c, r)
					draw_texture(tex["pine"], Vector2(c * T + (h >> 4) % 5 - 2, r * T - T + (h >> 7) % 3 - 1))
	if show_facing and facing_tile.x >= 0:
		draw_rect(Rect2(facing_tile * T, Vector2(T, T)).grow(-0.5), Color(1, 1, 1, 0.55), false, 1.0)


## What goes on top of the painted ground: ripples on the water, the field's soil and crops,
## flowers, rocks, bushes and fences. Small things are nudged off the tile grid a little.
func _draw_ground(c: int, r: int) -> void:
	var x := c * T
	var y := r * T
	var ch := Areas.ground(area, Vector2i(c, r))
	var h := _h(c, r)
	if ch == "w":
		_draw_ripples(c, r, h)
		return
	var jx := float((h >> 3) % 5 - 2)  # -2..2 px
	var jy := float((h >> 6) % 5 - 2)
	if ch == "f":
		_r(x, y, T, T, "#fff0b41a")
		var f = Game.field.get(Game.key(Vector2i(c, r)))
		if f != null:
			_tile_tex(5 if f["water"] else 4, x, y)
			if f.get("dead", false):
				draw_texture(tex["withered"], Vector2(x, y))
			elif f["crop"] != "":
				var need: int = Game.CROPS[f["crop"]]["days"]
				var age: int = f["age"]
				var stage := 3 if age >= need else (0 if age == 0 else (1 if float(age) / need < 0.5 else 2))
				draw_texture_rect_region(tex[f["crop"] + "_stages"], Rect2(x, y, T, T), Rect2(stage * T, 0, T, T))
	elif ch == "d":
		if Game.season() != "winter":  # no flowers in the snow
			draw_texture(tex["flowers"], Vector2(x + jx, y + jy))
	elif ch == "r" and not Mine.is_broken(area, Vector2i(c, r)):
		draw_texture(tex["rock"], Vector2(x + jx * 0.5, y + jy * 0.5))
	elif ch == "u":
		draw_texture(tex["bush"], Vector2(x + jx * 0.5, y + jy * 0.5))
	elif ch == "x":
		var wd := "#a8743f"
		if tile(Vector2i(c - 1, r)) == "x" or tile(Vector2i(c + 1, r)) == "x":
			_r(x, y + 6, T, 2, wd)
			_r(x, y + 10, T, 2, wd)
		if tile(Vector2i(c, r - 1)) == "x" or tile(Vector2i(c, r + 1)) == "x":
			_r(x + 7, y, 2, T, wd)
		_r(x + 6, y + 4, 4, 10, "#7a4c29")
		_r(x + 6, y + 4, 4, 1, "#c08a52")


func _draw_tree(c: int, r: int) -> void:
	var h := _h(c, r)
	# Nudged up to 2 px and sized a little differently, so rows of trees look grown, not planted.
	var x := c * T + (h >> 4) % 5 - 2
	var y := r * T + (h >> 7) % 3 - 1
	_r(x + 6, y + 10, 4, 6, "#6b4423")
	var odd := h % 2 == 1
	var big := 7.0 + float((h >> 10) % 3) * 0.75
	match Game.season():
		"summer":
			draw_circle(Vector2(x + 8, y + 7), big, Color("#3a8a35") if odd else Color("#2f7d30"))
			draw_circle(Vector2(x + 6, y + 5), 3.5, Color("#5aaa45"))
		"fall":
			draw_circle(Vector2(x + 8, y + 7), big, Color("#d0782a") if odd else Color("#b85a24"))
			draw_circle(Vector2(x + 6, y + 5), 3.5, Color("#e9a23a"))
		"winter":  # bare branches with snow
			_r(x + 7, y + 2, 2, 9, "#6b4423")
			_r(x + 3, y + 4, 4, 1, "#6b4423")
			_r(x + 9, y + 3, 4, 1, "#6b4423")
			_r(x + 4, y + 7, 3, 1, "#6b4423")
			_r(x + 9, y + 6, 3, 1, "#6b4423")
			_r(x + 3, y + 3, 4, 1, "#f4f8fc")
			_r(x + 9, y + 2, 4, 1, "#f4f8fc")
			_r(x + 7, y + 1, 2, 1, "#f4f8fc")
		_:
			draw_circle(Vector2(x + 8, y + 7), big, Color("#2f7a3a") if odd else Color("#2a6e35"))
			draw_circle(Vector2(x + 6, y + 5), 3.5, Color("#3f9448"))
	var hits := Wood.hits(area, Vector2i(c, r))
	if hits > 0:  # half-chopped: a pale cut in the trunk and wood chips at its foot
		_r(x + 6, y + 14, 3, 2, "#e8c99a")
		for i in hits:
			_r(x + 2 + i * 9 % 12, y + 15, 2, 1, "#d2a86e")


func _draw_buildings() -> void:
	# farmhouse (cols 2-5, rows 1-3)
	var x := 2 * T
	var y := 1 * T
	_r(x + 2, y + 16, 60, 32, "#ecd9b0")
	_r(x + 2, y + 46, 60, 2, "#cdb88d")
	_r(x, y + 2, 64, 16, "#b7473a")
	_r(x + 4, y, 56, 4, "#9c3a2f")
	for i in 4:
		_r(x, y + 5 + i * 4, 64, 1, "#a03e33")
	_r(x + 48, y - 1, 6, 6, "#8a7a6a")
	_r(x + 20, y + 34, 10, 14, "#7a4a2a")
	_r(x + 27, y + 41, 2, 2, "#e9c46a")
	_r(x + 40, y + 24, 14, 10, "#6b4423")
	_r(x + 41, y + 25, 12, 8, "#9fd3f0")
	_r(x + 47, y + 25, 1, 8, "#6b4423")
	_r(x + 41, y + 29, 12, 1, "#6b4423")
	_r(x + 6, y + 24, 10, 10, "#6b4423")
	_r(x + 7, y + 25, 8, 8, "#9fd3f0")
	_r(x + 7, y + 33, 8, 2, "#d8434e")
	# shipping bin
	draw_texture(tex["bin"], Vector2(8 * T, 2 * T))
	var binned := 0
	for k in Game.bin:
		binned += Game.bin[k]
	if binned > 0:
		_r(8 * T + 3, 2 * T - 1, 4, 3, "#d8434e")
		_r(8 * T + 8, 2 * T - 2, 4, 4, "#f08a2c")
	# seed stall (cols 14-16, rows 1-2)
	x = 14 * T
	y = 1 * T
	_r(x + 2, y + 8, 2, 22, "#7a4c29")
	_r(x + 44, y + 8, 2, 22, "#7a4c29")
	_r(x, y + 18, 48, 14, "#b07a45")
	_r(x, y + 18, 48, 2, "#cf9a60")
	for i in 6:
		var stripe := "#f4efe4" if i % 2 else "#d0463c"
		_r(x + i * 8, y + 1, 8, 10, stripe)
		_r(x + i * 8 + 2, y + 11, 4, 2, stripe)
	for g in [["#d8434e", 6], ["#f08a2c", 16], ["#e9762b", 27], ["#f4d34d", 37]]:
		_r(x + g[1], y + 14, 7, 4, g[0])
		_r(x + g[1] + 2, y + 13, 3, 1, "#3f8a35")
	_r(x + 16, y + 24, 16, 6, "#f6ecd2")
	_r(x + 18, y + 26, 12, 1, "#6b4423")
	_r(x + 18, y + 28, 8, 1, "#6b4423")


# ---------- painted ground ----------

## Classes that blend with grass at their edges: P dirt path, C cobbles, Q plaza paving,
## G garden soil (spring), W water, B bridge (never blends). "" is grass.
func _class_of(c: Vector2i) -> String:
	c = c.clamp(Vector2i.ZERO, Vector2i(cols - 1, rows - 1))  # off the map: same as the edge
	var ch := Areas.ground(area, c)
	if ch == "E":
		ch = "p" if area == "farm" or area == "forest" else "c"
	match ch:
		"p": return "P"
		"c": return "C"
		"q": return "Q"
		"w": return "W"
		"=": return "B"
		"g": return "G" if Game.season() == "spring" else ""
	return ""


func _cls_at(c: int, r: int) -> String:
	return _cls[clampi(r, 0, rows - 1)][clampi(c, 0, cols - 1)]


func _refresh_ground() -> void:
	if _ground == null or cols == 0:
		return
	var key := area + "/" + Game.season()
	if key == _ground_key:
		return
	_ground_key = key
	if not _ground_cache.has(key):
		_ground_cache[key] = ImageTexture.create_from_image(_paint_ground())
		_cls_cache[key] = _cls
	_cls = _cls_cache[key]  # the tile classes go with the painted ground (water ripples read them)
	_ground.texture = _ground_cache[key]
	var mat := _ground.material as ShaderMaterial
	mat.set_shader_parameter("map_px", pixel_size())
	mat.set_shader_parameter("strength", 0.3 if Game.season() == "winter" else 1.0)


func _img(k: String) -> Image:
	var im: Image = tex[k].get_image()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	return im


## Paint the whole area's ground into one image. Tiles are copied from the tile art, then
## every pixel near an edge between grass and something else is decided by blending the
## tile grid smoothly (rounded corners) plus a little noise (wobbly edges), with a darker
## line of grass along paths and a pale line of shore along water.
func _paint_ground() -> Image:
	if Mine.is_cave(area):
		_cls = []
		return Mine.paint_cave(area, cols, rows)
	var si: int = Game.SEASONS.find(Game.season())
	var winter := Game.season() == "winter"
	var grass := _img("grass_seasons")
	for y in grass.get_height():  # mark grass pixels (alpha 254) for the tint patches
		for x in grass.get_width():
			var g := grass.get_pixel(x, y)
			g.a8 = 254
			grass.set_pixel(x, y, g)
	var tiles := _img("tiles")
	var town := _img("town")
	var water := Color("#b9dcf2") if winter else Color("#4a92d6")
	var shore := Color("#f4f8fc") if winter else Color("#8cc4f2")
	_cls = []
	for r in rows:
		var row := []
		for c in cols:
			row.append(_class_of(Vector2i(c, r)))
		_cls.append(row)
	var img := Image.create(cols * T, rows * T, false, Image.FORMAT_RGBA8)
	# 1. plain tiles
	for r in rows:
		for c in cols:
			var k: String = _cls[r][c]
			var at := Vector2i(c * T, r * T)
			if k == "W":
				img.fill_rect(Rect2i(at, Vector2i(T, T)), water)
			else:
				var src := _src(k, c, r, si)
				img.blit_rect(grass if k == "" else (tiles if k == "P" else town), Rect2i(src, Vector2i(T, T)), at)
	# 2. soft edges, only around tiles that touch a different class
	var nz := FastNoiseLite.new()
	nz.seed = 11
	nz.frequency = 0.11
	for r in rows:
		for c in cols:
			if not _mixed(c, r):
				continue
			var own: String = _cls[r][c]
			if own == "B":
				continue
			for py in T:
				for px in T:
					var X := c * T + px
					var Y := r * T + py
					var u := (X + 0.5) / T - 0.5
					var v := (Y + 0.5) / T - 0.5
					var c0 := floori(u)
					var r0 := floori(v)
					var fx := u - c0
					var fy := v - r0
					var k00 := _cls_at(c0, r0)
					var k10 := _cls_at(c0 + 1, r0)
					var k01 := _cls_at(c0, r0 + 1)
					var k11 := _cls_at(c0 + 1, r0 + 1)
					if own == "" and k00 == "" and k10 == "" and k01 == "" and k11 == "":
						continue  # deep in the grass
					if own != "" and k00 != "" and k10 != "" and k01 != "" and k11 != "":
						continue  # deep in the path / water
					var ws := {}
					var total := 0.0
					for q in 4:
						var k := _cls_at(c0 + (q & 1), r0 + (q >> 1))
						if k == "":
							continue
						var w := (fx if q & 1 else 1.0 - fx) * (fy if q >> 1 else 1.0 - fy)
						total += w
						ws[k] = ws.get(k, 0.0) + w
					var thr := 0.5 + nz.get_noise_2d(X, Y) * 0.2
					if own != "":
						if total < thr:  # grass creeps in
							img.set_pixel(X, Y, _shade(grass.get_pixel(_src("", c, r, si).x + px, py), total, thr))
						elif own == "W" and total < thr + 0.07:
							img.set_pixel(X, Y, shore)
					elif total >= thr:  # the path / water spills onto this grass tile
						var best := ""
						for k in ws:
							if k != "B" and (best == "" or ws[k] > ws[best]):
								best = k
						if best == "W":
							img.set_pixel(X, Y, shore if total < thr + 0.07 else water)
						elif best != "":
							var s := _src(best, c, r, si)
							img.set_pixel(X, Y, (tiles if best == "P" else town).get_pixel(s.x + px, s.y + py))
					elif total > thr - 0.07:
						img.set_pixel(X, Y, _shade(img.get_pixel(X, Y), total, thr))
	# 3. little things scattered on plain grass, off the tile grid
	var base := grass.get_pixel(si * 3 * T + 8, 8)
	_scatter(img, winter, base)
	return img


## A grass pixel right at the edge of a path or water is a little darker.
func _shade(col: Color, total: float, thr: float) -> Color:
	if total > thr - 0.07:
		col = Color(col.r * 0.8, col.g * 0.84, col.b * 0.8, col.a)
	return col


func _mixed(c: int, r: int) -> bool:
	var k: String = _cls[r][c]
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if _cls_at(c + dx, r + dy) != k:
				return true
	return false


## Where a class's tile art is (top-left pixel) in its sheet, for tile (c, r).
func _src(k: String, c: int, r: int, si: int) -> Vector2i:
	var h := _h(c, r)
	match k:
		"P": return Vector2i(3 * T, 0)
		"C": return Vector2i((h % 3) * T, 0)
		"Q": return Vector2i((4 if h % 9 == 0 else 3) * T, 0)
		"G": return Vector2i(7 * T, 0)
		"B": return Vector2i(5 * T, 0)
	return Vector2i((si * 3 + h % 3) * T, 0)


## base: the season's grass colour, so tufts match it (green in summer, gold in fall).
func _scatter(img: Image, winter: bool, base: Color) -> void:
	var dark := Color("#8fa9b8") if winter else base.darkened(0.3)
	var light := Color("#ffffff") if winter else base.lightened(0.25)
	dark.a8 = 254
	light.a8 = 254
	var spring := Game.season() == "spring"
	var petals := [Color("#f4efe4"), Color("#f4d34d"), Color("#e48ab4"), Color("#9ab8f0")]
	for r in rows:
		for c in cols:
			if _cls[r][c] != "" or _mixed(c, r) or not ".t".contains(Areas.ground(area, Vector2i(c, r))):
				continue
			var h := _h(c * 3 + 1, r * 5 + 2)
			if h % 7 > 2:
				continue
			var x := c * T + 2 + (h >> 4) % 12
			var y := r * T + 3 + (h >> 8) % 11
			match (h >> 12) % 5:
				0, 1:  # a tuft of grass
					for p in [Vector2i(0, 0), Vector2i(1, -1), Vector2i(2, 0), Vector2i(3, -1)]:
						img.set_pixel(x + p.x, y + p.y, dark)
					img.set_pixel(x + 1, y, light)
				2:  # a lighter tuft
					for p in [Vector2i(0, 0), Vector2i(1, -1), Vector2i(2, 0)]:
						img.set_pixel(x + p.x, y + p.y, light)
				3:  # a pebble
					img.set_pixel(x, y, Color("#8a8f86"))
					img.set_pixel(x + 1, y, Color("#a9ada2"))
					img.set_pixel(x + 1, y - 1, Color("#c8cbbf"))
				_:  # a tiny flower (not in winter; more in spring)
					if winter or (not spring and (h >> 16) % 2 == 0):
						continue
					var col: Color = petals[(h >> 18) % petals.size()]
					img.set_pixel(x, y + 1, dark)
					img.set_pixel(x, y, Color("#f4d34d") if col != Color("#f4d34d") else Color("#f08a2c"))
					for p in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
						img.set_pixel(x + p.x, y + p.y, col)


## Water sparkles, kept away from the edges so they don't paint over the shore.
func _draw_ripples(c: int, r: int, h: int) -> void:
	var x := c * T
	var y := r * T
	var lo := Vector2i(4 if _cls_at(c - 1, r) != "W" else 1, 4 if _cls_at(c, r - 1) != "W" else 1)
	var hi := Vector2i(12 if _cls_at(c + 1, r) != "W" else 15, 12 if _cls_at(c, r + 1) != "W" else 15)
	var a: Array
	if Game.season() == "winter":
		a = [[h % 11 + 1, (h >> 5) % 11 + 2, 5, "#e6f4fc"], [(h >> 9) % 12, (h >> 13) % 10 + 3, 3, "#9cc8e6"]]
	else:
		var o := int(_t * 1000.0 / 350.0)
		a = [[(h + o) % 11 + 1, (h >> 5) % 11 + 2, 4, "#8cc4f2"], [((h >> 9) + o * 2) % 12, (h >> 13) % 10 + 3, 3, "#6fb0ea"]]
	for s in a:
		var sx: int = clampi(s[0], lo.x, hi.x - s[2])
		var sy: int = clampi(s[1], lo.y, hi.y - 1)
		if hi.x - lo.x >= s[2]:
			_r(x + sx, y + sy, s[2], 1, s[3])
