## A character drawn from a sheet of 4 columns (stand, step A, stand, step B) and rows
## down, left, right, up, plus an optional 5th row: a 4-frame dodge roll drawn facing right.
## Frames can be any size (the chibi sheets are 24x24); the feet stay on the 16x16 tile.
## Villagers walk tile to tile (try_move). The player walks freely in 8 directions
## (move_free): `px` is the pixel spot of its feet cell and `tile` is the tile under its feet.
class_name Walker
extends Sprite2D

const DIRS := {"up": Vector2i.UP, "down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT}
const ROW := {"down": 0, "left": 1, "right": 2, "up": 3}

@export var step_time := 0.15

var tile := Vector2i.ZERO
var dir := "down"
var bubble := false  # show a "!" above the head
var chat_time := 0.0  # seconds left to show a "..." bubble (villagers gossiping)
## Top-left of the 16x16 cell the feet stand in, in art pixels (not snapped to tiles).
var px := Vector2.ZERO
## Free-walk speed in art pixels per second (one tile per step_time, like a villager's step).
var speed := 16.0 / 0.15
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _t := 1.0
var _anim := 0.0
var _walking := false  # set by move_free this frame

## Dodge roll: a quick tumble about 4 tiles long. It slides along walls like walking.
const ROLL_TIME := 0.28
const ROLL_SPEED := 2.2  # times walking speed
const ROLL_COOLDOWN := 0.2  # after a roll ends, before the next can start
## Set by CombatSkill.tune_roll() before each player roll (combat perks).
var roll_reach := 1.0      # x roll length
var roll_cool_add := 0.0   # + seconds of cooldown
var _roll_left := 0.0
var _roll_cool := 0.0
var _roll_vec := Vector2.ZERO

## The feet hitbox inside the 16x16 cell (small, so you can squeeze past corners).
const FEET := Rect2(3, 10, 10, 6)


func setup(sheet: Texture2D, at: Vector2i) -> void:
	texture = sheet
	hframes = 4
	vframes = maxi(1, roundi(sheet.get_height() / (sheet.get_width() / 4.0)))
	centered = false
	place(at)


func place(at: Vector2i, facing := "down") -> void:
	tile = at
	px = Vector2(at) * 16.0
	_from = px
	_to = px
	_t = 1.0
	_walking = false
	_roll_left = 0.0
	dir = facing
	_update()


func is_moving() -> bool:
	return _t < 1.0 or _walking


## True while gliding one tile step (try_move or walk_to); free walking doesn't count.
func is_stepping() -> bool:
	return _t < 1.0


## Every tile the feet hitbox touches (one to four). Villagers don't step onto these.
func occupies(c: Vector2i) -> bool:
	return _feet_tiles(px).has(c)


func _feet_tiles(at: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var a := at + FEET.position
	var b := a + FEET.size - Vector2(0.01, 0.01)
	for y in range(floori(a.y / 16.0), floori(b.y / 16.0) + 1):
		for x in range(floori(a.x / 16.0), floori(b.x / 16.0) + 1):
			out.append(Vector2i(x, y))
	return out


func _tile_at(at: Vector2) -> Vector2i:
	var f := at + FEET.get_center()
	return Vector2i(floori(f.x / 16.0), floori(f.y / 16.0))


## Can the feet move to `at`? Tiles the feet already touch never block (so a villager
## stepping next to you can't trap you).
func _fits(at: Vector2, blocked: Callable) -> bool:
	var now := _feet_tiles(px)
	for c in _feet_tiles(at):
		if not now.has(c) and blocked.call(c):
			return false
	return true


## Walk freely for one frame. v is the input direction (any length; diagonals are
## normalized so they aren't faster). Slides along walls, and nudges around corners
## when you walk straight at a gap you're slightly off from. Returns true if it moved.
func move_free(v: Vector2, delta: float, blocked: Callable) -> bool:
	_walking = false
	if v == Vector2.ZERO:
		return false
	_t = 1.0
	_face_vec(v)
	_walking = _slide(v.normalized() * speed * delta, blocked)
	if _walking:
		_anim += delta
	return _walking


## Can a roll start now? (Needs the roll row in the sheet, and not mid-step or cooling down.)
func can_roll() -> bool:
	return vframes >= 5 and _roll_left <= 0.0 and _roll_cool <= 0.0 and _t >= 1.0


func is_rolling() -> bool:
	return _roll_left > 0.0


## Start a dodge roll toward v (or the way we face if v is zero). Returns false if it can't.
func roll(v: Vector2) -> bool:
	if not can_roll():
		return false
	if v == Vector2.ZERO:
		v = Vector2(DIRS[dir])
	_face_vec(v)
	_roll_vec = v.normalized()
	_roll_left = ROLL_TIME
	_update()
	return true


## Move one frame of the roll. Call instead of move_free while is_rolling().
func roll_step(delta: float, blocked: Callable) -> void:
	if _roll_left <= 0.0:
		return
	var dt := minf(delta, _roll_left)
	_slide(_roll_vec * speed * ROLL_SPEED * roll_reach * dt, blocked)
	_roll_left -= delta
	if _roll_left <= 0.0:
		_roll_left = 0.0
		_roll_cool = maxf(0.0, ROLL_COOLDOWN + roll_cool_add)
	_update()


## Move the feet by step, sliding along walls. Returns true if they moved.
func _slide(step: Vector2, blocked: Callable) -> bool:
	var start := px
	for axis in 2:
		var d := step[axis]
		if d == 0.0:
			continue
		var n := px
		n[axis] += d
		if _fits(n, blocked):
			px = n
		elif step[1 - axis] == 0.0:
			_nudge(axis, d, blocked)
	tile = _tile_at(px)
	_update()
	return px != start


## Walking straight into a wall: if the opening is within 6 px to the side, slide toward it.
func _nudge(axis: int, d: float, blocked: Callable) -> void:
	var other := 1 - axis
	var centre := roundf(px[other] / 16.0) * 16.0
	var off := centre - px[other]
	if absf(off) < 0.01 or absf(off) > 6.0:
		return
	var probe := Vector2.ZERO
	probe[other] = centre
	probe[axis] = px[axis] + signf(d) * 2.0
	if not _fits(probe, blocked):
		return
	var n := px
	n[other] += signf(off) * minf(absf(off), absf(d))
	if _fits(n, blocked):
		px = n


func _face_vec(v: Vector2) -> void:
	var h := "" if v.x == 0.0 else ("right" if v.x > 0.0 else "left")
	var vv := "" if v.y == 0.0 else ("down" if v.y > 0.0 else "up")
	if h != "" and vv != "":
		if dir != h and dir != vv:  # diagonal: keep facing one of the two, else face sideways
			dir = h
	else:
		dir = h if h != "" else vv


func facing_tile() -> Vector2i:
	return tile + DIRS[dir]


func face_toward(c: Vector2i) -> void:
	var d := c - tile
	if absi(d.x) >= absi(d.y):
		dir = "right" if d.x > 0 else "left"
	else:
		dir = "down" if d.y > 0 else "up"
	_update()


## Try one step. blocked is a Callable(Vector2i) -> bool.
func try_move(d: String, blocked: Callable) -> bool:
	dir = d
	var n: Vector2i = tile + DIRS[d]
	if blocked.call(n):
		_update()
		return false
	_glide(n)
	return true


## Glide to the middle of tile c (next to us, or where the feet already are).
func _glide(c: Vector2i) -> void:
	_from = px
	_to = Vector2(c) * 16.0
	tile = c
	_t = 0.0 if _from != _to else 1.0


func _process(delta: float) -> void:
	chat_time = maxf(0.0, chat_time - delta)
	if _roll_left <= 0.0:
		_roll_cool = maxf(0.0, _roll_cool - delta)
	if _t < 1.0:
		# Same speed whether gliding a whole tile or finishing a part step.
		var dist := maxf(1.0, _from.distance_to(_to))
		_t = minf(1.0, _t + delta / step_time * 16.0 / dist)
		_anim += delta
		px = _from.lerp(_to, _t)
	_update()
	_walking = false
	queue_redraw()


func _update() -> void:
	if texture == null:
		return
	position = px.round() + _offset()
	flip_h = false
	if _roll_left > 0.0:
		var i := clampi(int((1.0 - _roll_left / ROLL_TIME) * 4.0), 0, 3)
		frame = 16 + i
		flip_h = _roll_vec.x < 0.0 or (_roll_vec.x == 0.0 and dir == "left")
		return
	var col := 0
	if _t < 1.0 or _walking:
		col = 1 if int(_anim / 0.12) % 2 == 0 else 3
	frame = ROW[dir] * 4 + col


## Where the frame's top-left goes so its bottom edge and centre line up with the feet cell.
func _offset() -> Vector2:
	if texture == null:
		return Vector2(0, -8)
	var fw := texture.get_width() / 4.0
	var fh := texture.get_height() / float(vframes)
	return Vector2(roundf((16.0 - fw) / 2.0), 16.0 - fh)


func _draw() -> void:
	var o := Vector2(-_offset().x, 0)
	if chat_time > 0.0 and visible:
		var y := -9.0
		draw_rect(Rect2(o.x + 3, y, 11, 6), Color.WHITE)
		draw_rect(Rect2(o.x + 5, y + 6, 2, 1), Color.WHITE)
		var n := int(Time.get_ticks_msec() / 300) % 4
		for i in n % 3 + 1:
			draw_rect(Rect2(o.x + 5 + i * 3, y + 3, 1, 1), Color("#3a2a1c"))
	elif bubble:
		var y := -9.0 + (int(Time.get_ticks_msec() / 400) % 2)
		draw_rect(Rect2(o.x + 5, y, 7, 7), Color.WHITE)
		draw_rect(Rect2(o.x + 6, y + 7, 2, 1), Color.WHITE)
		draw_rect(Rect2(o.x + 8, y + 1, 1, 3), Color("#d8434e"))
		draw_rect(Rect2(o.x + 8, y + 5, 1, 1), Color("#d8434e"))
