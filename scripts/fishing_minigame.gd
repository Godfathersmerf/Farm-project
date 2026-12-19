## The fishing minigame, a small panel above the hotbar. One button (Space, E, Enter or a click):
##   1. Wait: the bobber floats. Pressing now is too soon and scares the fish off.
##   2. Bite: "!" pops up. Press within the time window to hook it.
##   3. Reel: a light glides along the line. Press while it is inside the calm (green) water
##      to reel in. Pressing outside it lets the line slip. Reel enough times before
##      three slips and the fish is yours. Harder fish: smaller calm zone, faster light, more reels.
## No rules here about which fish or what it pays: main.gd and fishing.gd decide that.
extends CanvasLayer

signal finished(fish_id: String, caught: bool, reason: String)

const W := 440.0
const H := 168.0
const BAR_X := 30.0
const BAR_W := 380.0
const MAX_SLIPS := 3
## Per level (1 easy .. 3 hard): calm zone width (share of the bar), light speed (bars per second),
## reels needed, and seconds to hook after the bite.
const LEVELS := {
	1: {"zone": 0.30, "speed": 0.55, "reels": 3, "hook": 1.3},
	2: {"zone": 0.22, "speed": 0.75, "reels": 4, "hook": 1.1},
	3: {"zone": 0.16, "speed": 0.95, "reels": 5, "hook": 0.9},
}

var active := false
var phase := ""  # "wait", "bite", "reel"
var fish_id := ""
var level := 1
var spot_name := ""
var hint := ""
var timer := 0.0
var marker := 0.0  # 0..1 along the bar
var dir := 1.0
var zone_start := 0.0
var zone_size := 0.3
var reels := 0
var slips := 0
var flash := 0.0
var flash_good := true
var rng := RandomNumberGenerator.new()
var _t := 0.0
var _panel: Control


func _ready() -> void:
	layer = 5
	_panel = Control.new()
	_panel.size = Vector2(W, H)
	_panel.position = Vector2((960 - W) / 2.0, 672 - 84 - H)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_panel)
	_panel.visible = false
	add_child(_panel)
	rng.randomize()


## Cast the line. `wait` is how long until the bite (random if negative).
func start(id: String, lvl: int, where: String, bites_hint := "", wait := -1.0) -> void:
	fish_id = id
	level = clampi(lvl, 1, 3)
	spot_name = where
	hint = bites_hint
	phase = "wait"
	timer = wait if wait >= 0.0 else rng.randf_range(1.4, 3.8)
	reels = 0
	slips = 0
	flash = 0.0
	active = true
	_panel.visible = true
	_panel.queue_redraw()


func cancel() -> void:
	if active:
		_finish(false, "You reel in your line.")


func reels_needed() -> int:
	return _tuning()["reels"]


func in_zone() -> bool:
	return marker >= zone_start and marker <= zone_start + zone_size


## The one button.
func press() -> void:
	if not active:
		return
	match phase:
		"wait":
			_finish(false, "Too soon! The ripple was just the wind, and the fish swam off.")
		"bite":
			_start_reel()
		"reel":
			flash = 0.25
			if in_zone():
				reels += 1
				flash_good = true
				if reels >= reels_needed():
					_finish(true, "")
					return
				_move_zone()
			else:
				slips += 1
				flash_good = false
				if slips >= MAX_SLIPS:
					_finish(false, "The line went slack and the fish slipped away. Next time!")
					return
	_panel.queue_redraw()


## This level's tuning, made easier by the Patient Angler perk (skills/exploration.gd).
func _tuning() -> Dictionary:
	return ExplorationSkill.minigame_level(LEVELS[level])


func _start_reel() -> void:
	phase = "reel"
	var L: Dictionary = _tuning()
	zone_size = L["zone"]
	marker = 0.0
	dir = 1.0
	_move_zone()


func _move_zone() -> void:
	var z := zone_start
	for i in 6:  # pick a new place, not right where it was
		z = rng.randf_range(0.0, 1.0 - zone_size)
		if absf(z - zone_start) > zone_size:
			break
	zone_start = z


func _finish(caught: bool, reason: String) -> void:
	active = false
	phase = ""
	_panel.visible = false
	finished.emit(fish_id, caught, reason)


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	flash = maxf(0.0, flash - delta)
	match phase:
		"wait":
			timer -= delta
			if timer <= 0.0:
				phase = "bite"
				timer = _tuning()["hook"]
		"bite":
			timer -= delta
			if timer <= 0.0:
				_finish(false, "It nibbled and swam off. Press as soon as you see the \"!\".")
				return
		"reel":
			# The light glides back and forth, easing near the ends like a fish tugging.
			var speed: float = _tuning()["speed"] * (0.75 + 0.25 * sin(_t * 3.1))
			marker += dir * speed * delta
			if marker >= 1.0:
				marker = 1.0
				dir = -1.0
			elif marker <= 0.0:
				marker = 0.0
				dir = 1.0
	_panel.queue_redraw()


# ---------- drawing ----------

func _draw_panel() -> void:
	var c := _panel
	var font := ThemeDB.fallback_font
	var ink := Color("#3a2a1c")
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color("#6b4423"))
	c.draw_rect(Rect2(Vector2(3, 3), Vector2(W - 6, H - 6)), Color("#f6ecd2"))
	c.draw_string(font, Vector2(16, 28), "Fishing in %s" % spot_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)
	# water strip
	var water := Rect2(16, 40, W - 32, 56)
	c.draw_rect(water, Color("#5a90b8"))
	for i in 7:  # little moving ripples
		var x := fmod(i * 61.0 + _t * 14.0, water.size.x - 20.0) + water.position.x + 4
		c.draw_line(Vector2(x, 60 + (i % 3) * 12), Vector2(x + 12, 60 + (i % 3) * 12), Color("#7fb8d9"), 2)
	var msg := ""
	match phase:
		"wait":
			var bob := sin(_t * 2.4) * 2.0
			_draw_bobber(Vector2(W / 2.0, 66 + bob), false)
			msg = "Waiting for a bite... (press when you see \"!\")"
		"bite":
			_draw_bobber(Vector2(W / 2.0, 72), true)
			c.draw_string(font, Vector2(W / 2.0 + 16, 62), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color("#e2483a"))
			msg = "A bite! Press now!"
		"reel":
			var bar := Rect2(BAR_X, 56, BAR_W, 24)
			c.draw_rect(bar, Color("#2f5f88"))
			var zc := Color("#7ed36a") if not (flash > 0.0 and not flash_good) else Color("#f0a23a")
			c.draw_rect(Rect2(BAR_X + zone_start * BAR_W, 56, zone_size * BAR_W, 24), zc)
			var mx := BAR_X + marker * BAR_W
			c.draw_circle(Vector2(mx, 68), 9, Color("#fffaf0"))
			c.draw_circle(Vector2(mx, 68), 5, Color("#f2d64b"))
			msg = "Press while the light is in the green water."
	if msg != "":
		c.draw_string(font, Vector2(16, 120), msg, HORIZONTAL_ALIGNMENT_LEFT, W - 32, 16, ink)
	if phase == "reel":
		for i in reels_needed():
			var on := i < reels
			c.draw_circle(Vector2(20 + i * 18, 146), 6, Color("#7ed36a") if on else Color("#d8ccb0"))
		for i in MAX_SLIPS:
			c.draw_circle(Vector2(W - 20 - i * 18, 146), 6, Color("#e2483a") if i < slips else Color("#d8ccb0"))
		var note := Color("#8a6a4a")
		c.draw_string(font, Vector2(20 + reels_needed() * 18, 151), "Reeled in %d of %d" % [reels, reels_needed()], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, note)
		c.draw_string(font, Vector2(W - 40 - MAX_SLIPS * 18 - 120, 151), "Slips %d of %d" % [slips, MAX_SLIPS], HORIZONTAL_ALIGNMENT_RIGHT, 120, 14, note)
	elif hint != "":
		c.draw_string(font, Vector2(16, 150), "Biting here now: " + hint, HORIZONTAL_ALIGNMENT_LEFT, W - 32, 14, Color("#8a6a4a"))


func _draw_bobber(at: Vector2, dipped: bool) -> void:
	var c := _panel
	c.draw_line(Vector2(at.x, 40), at - Vector2(0, 6), Color("#e8ecef"), 1)
	if dipped:
		c.draw_circle(at, 9, Color("#7fb8d9"))
	c.draw_circle(at - Vector2(0, 2), 6, Color("#e2483a"))
	c.draw_rect(Rect2(at.x - 6, at.y - 2, 12, 6), Color("#ffffff"))
