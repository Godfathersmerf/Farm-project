## On-screen controls for phones and tablets: a round D-pad, a Use button, a Tool button, a
## Roll button and a Memory button. They press the same keys the keyboard does (WASD, Space, Q, Shift, M), so the game
## code doesn't need to know about touch. The D-pad has 8 directions: touch between two arrows
## to walk diagonally, and slide your thumb around without lifting it. Every control follows its
## own finger, so you can hold the pad and tap Use at the same time. Tapping the map still walks
## there, and the hotbar and dialog buttons can be tapped directly. Shown only on touchscreens.
class_name TouchControls
extends CanvasLayer

const PAD_SIZE := 210.0
const DEAD_ZONE := 0.22  # fraction of the pad's radius where nothing is pressed

var main: Node  # main.gd, to hide the pad while a dialog is open
var _pad: Control
var _right: Control
var _pad_finger := -1
var _pad_vec := Vector2.ZERO  # the direction shown on the pad
var _held := {}  # key -> true, the keys the pad holds down now
var _buttons: Array = []  # [Panel, key, finger]


static func wanted() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_pad = Control.new()
	# STOP swallows the mouse clicks Godot makes from touches, so the pad doesn't also tap-to-walk.
	_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_pad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_pad.offset_left = 16
	_pad.offset_top = -78 - PAD_SIZE
	_pad.offset_right = 16 + PAD_SIZE
	_pad.offset_bottom = -78
	_pad.draw.connect(_draw_pad)
	root.add_child(_pad)

	_right = Control.new()
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_right.offset_left = -16 - 200
	_right.offset_top = -78 - 200
	_right.offset_right = -16
	_right.offset_bottom = -78
	root.add_child(_right)
	_button(_right, "Use", Vector2(80, 80), Vector2(120, 120), KEY_SPACE, 30)
	_button(_right, "Tool", Vector2(0, 110), Vector2(72, 72), KEY_Q, 18)
	_button(_right, "Memory", Vector2(60, 0), Vector2(110, 56), KEY_M, 16)
	_button(_right, "Roll", Vector2(-24, 28), Vector2(72, 72), KEY_SHIFT, 18)


func _process(_delta: float) -> void:
	if main == null:
		return
	var fishing: bool = main.fishing_game != null and main.fishing_game.active
	var dialog: bool = main.hud.is_open()
	var pad_on := not dialog and not fishing
	if not pad_on and _pad.visible:
		_pad_finger = -1
		_set_dir(Vector2.ZERO)
	_pad.visible = pad_on
	_right.visible = fishing or not dialog


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var i: int = event.index
		if event.pressed:
			if _pad.visible and _in_pad(event.position):
				_pad_finger = i
				_pad_from(event.position)
				return
			for b in _buttons:
				var p: Control = b[0]
				if b[2] == -1 and p.is_visible_in_tree() and p.get_global_rect().has_point(event.position):
					b[2] = i
					_press_look(b, true)
					_send(b[1], true)
					return
		else:
			if i == _pad_finger:
				_pad_finger = -1
				_set_dir(Vector2.ZERO)
			for b in _buttons:
				if b[2] == i:
					b[2] = -1
					_press_look(b, false)
					_send(b[1], false)
	elif event is InputEventScreenDrag and event.index == _pad_finger:
		_pad_from(event.position)


func _in_pad(p: Vector2) -> bool:
	var r := _pad.get_global_rect()
	return r.get_center().distance_to(p) <= r.size.x * 0.5


## Turn a touch on the pad into one of 8 directions (or none in the middle).
func _pad_from(p: Vector2) -> void:
	var r := _pad.get_global_rect()
	var d := p - r.get_center()
	if d.length() < r.size.x * 0.5 * DEAD_ZONE:
		_set_dir(Vector2.ZERO)
		return
	var a := snappedf(d.angle(), PI / 4.0)
	var v := Vector2.from_angle(a)
	_set_dir(Vector2(roundf(v.x), roundf(v.y)))


func _set_dir(v: Vector2) -> void:
	var want := {}
	if v.x < 0:
		want[KEY_A] = true
	if v.x > 0:
		want[KEY_D] = true
	if v.y < 0:
		want[KEY_W] = true
	if v.y > 0:
		want[KEY_S] = true
	for k in _held.keys():
		if not want.has(k):
			_send(k, false)
	for k in want:
		if not _held.has(k):
			_send(k, true)
	_held = want
	if v != _pad_vec:
		_pad_vec = v
		_pad.queue_redraw()


## The keys the pad is holding (for tests).
func held_keys() -> Array:
	return _held.keys()


func _draw_pad() -> void:
	var mid := _pad.size / 2.0
	var r := _pad.size.x / 2.0
	_pad.draw_circle(mid, r, Color(0.1, 0.08, 0.06, 0.45))
	_pad.draw_arc(mid, r - 1, 0, TAU, 64, Color(1, 0.95, 0.8, 0.6), 2.0, true)
	if _pad_vec != Vector2.ZERO:
		_pad.draw_circle(mid + _pad_vec.normalized() * r * 0.55, r * 0.3, Color(0.95, 0.85, 0.55, 0.6))
	for i in 8:
		var a := i * PI / 4.0 - PI / 2.0
		var big := i % 2 == 0
		var tip := mid + Vector2.from_angle(a) * r * (0.82 if big else 0.74)
		var s := r * (0.16 if big else 0.1)
		var pts := PackedVector2Array([tip, tip - Vector2.from_angle(a) * s * 1.4 + Vector2.from_angle(a + PI / 2) * s,
			tip - Vector2.from_angle(a) * s * 1.4 - Vector2.from_angle(a + PI / 2) * s])
		_pad.draw_colored_polygon(pts, Color(1, 0.95, 0.8, 0.9 if big else 0.6))


func _button(parent: Control, text: String, pos: Vector2, size: Vector2, key: Key, font := 32) -> void:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.1, 0.08, 0.06, 0.45)
	box.border_color = Color(1, 0.95, 0.8, 0.6)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(minf(size.x, size.y) / 2))
	p.add_theme_stylebox_override("panel", box)
	var l := Label.new()
	l.text = text
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	parent.add_child(p)
	var down := box.duplicate()
	down.bg_color = Color(0.95, 0.85, 0.55, 0.6)
	_buttons.append([p, key, -1, box, down])


func _press_look(b: Array, on: bool) -> void:
	var p: Panel = b[0]
	p.add_theme_stylebox_override("panel", b[4] if on else b[3])


func _send(key: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)
