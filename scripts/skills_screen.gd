## The skills screen: player level and XP, skill points, and the four perk trees
## (farming, combat, speech, exploration). Rules live in progress.gd; this only shows them.
## Opened with K or the "Lv" button in the top bar (hud.gd). Built for touch: big buttons,
## tap a perk to read it, tap Learn to spend points.
class_name SkillsScreen
extends PanelContainer

const COL_W := 172.0
const ROW_H := 90.0
const PERK_SIZE := Vector2(158, 62)
const INK := Color("#3a2a1c")
const CREAM := Color("#f6ecd2")
const ACCENT := Color("#f0a23a")
const LEARNED := Color("#7ed36a")
const SKILL_COLORS := {"farming": Color("#7ed36a"), "combat": Color("#e0645a"), "speech": Color("#f0a23a"), "exploration": Color("#6fb6e8")}

var skill := "farming"
var picked := ""
var _level: Label
var _xp: ProgressBar
var _xp_text: Label
var _sp: Label
var _tabs := {}
var _hint: Label
var _skill_xp: ProgressBar
var _skill_text: Label
var _tree: Control
var _perk_buttons := {}
var _empty: Label
var _d_name: Label
var _d_desc: Label
var _d_status: Label
var _learn: Button
var box: Callable  # hud._box, for matching styles


func build(style: Callable) -> void:
	box = style
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 14
	offset_right = -14
	offset_top = 44
	offset_bottom = -10
	add_theme_stylebox_override("panel", box.call(Color(0.09, 0.19, 0.13, 0.97), ACCENT, 2, 12, 12))
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	_level = Label.new()
	_level.add_theme_font_size_override("font_size", 26)
	head.add_child(_level)
	var xb := VBoxContainer.new()
	xb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(xb)
	_xp = _bar(Color("#f0d060"), 200)
	xb.add_child(_xp)
	_xp_text = Label.new()
	_xp_text.add_theme_font_size_override("font_size", 14)
	xb.add_child(_xp_text)
	_sp = Label.new()
	_sp.add_theme_font_size_override("font_size", 20)
	_sp.add_theme_color_override("font_color", ACCENT)
	head.add_child(_sp)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var close_btn := Button.new()
	close_btn.text = "Close (K)"
	close_btn.custom_minimum_size = Vector2(120, 46)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	for k in Skills.SKILLS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(func(): show_skill(k))
		tabs.add_child(b)
		_tabs[k] = b

	var hr := HBoxContainer.new()
	hr.add_theme_constant_override("separation", 12)
	v.add_child(hr)
	_skill_xp = _bar(LEARNED, 160)
	_skill_xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hr.add_child(_skill_xp)
	_skill_text = Label.new()
	_skill_text.add_theme_font_size_override("font_size", 15)
	hr.add_child(_skill_text)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", Color("#cfe3c8"))
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hr.add_child(_hint)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	v.add_child(body)
	_tree = Control.new()
	_tree.custom_minimum_size = Vector2(COL_W * 3, ROW_H * 4)
	_tree.draw.connect(_draw_links)
	body.add_child(_tree)
	_empty = _ink_label(18)
	_empty.add_theme_color_override("font_color", CREAM)
	_empty.position = Vector2(20, 120)
	_empty.size = Vector2(COL_W * 3 - 40, 80)
	_empty.text = "This tree's perks are still being written. Points you earn here wait for them."
	_tree.add_child(_empty)

	var det := PanelContainer.new()
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det.add_theme_stylebox_override("panel", box.call(CREAM, Color("#6b4423"), 2, 10, 12))
	body.add_child(det)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	det.add_child(dv)
	_d_name = _ink_label(22)
	dv.add_child(_d_name)
	_d_desc = _ink_label(17)
	dv.add_child(_d_desc)
	_d_status = _ink_label(15)
	dv.add_child(_d_status)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(fill)
	_learn = Button.new()
	_learn.custom_minimum_size = Vector2(0, 54)
	_learn.add_theme_font_size_override("font_size", 19)
	_learn.pressed.connect(func():
		if picked == "":
			return
		if Skills.learn(picked):
			Game.toast.emit("Learned %s!" % Skills.perk(picked)["name"])
		refresh())
	dv.add_child(_learn)
	Game.changed.connect(func(): if visible: refresh())


func _bar(c: Color, w: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(w, 16)
	b.show_percentage = false
	b.add_theme_stylebox_override("background", box.call(Color("#0e1d14"), Color.TRANSPARENT, 0, 6, 0))
	b.add_theme_stylebox_override("fill", box.call(c, Color.TRANSPARENT, 0, 6, 0))
	return b


func _ink_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	return l


func open() -> void:
	visible = true
	_paused(true)
	# Start on a tree you can spend in, if any.
	if int(Game.skills["points"][skill]) == 0:
		for k in Skills.SKILLS:
			if int(Game.skills["points"][k]) > 0:
				skill = k
				break
	show_skill(skill)


func close() -> void:
	visible = false
	_paused(false)


func _paused(on: bool) -> void:
	Game.paused = on


func show_skill(k: String) -> void:
	skill = k
	picked = ""
	for b in _perk_buttons.values():
		b.queue_free()
	_perk_buttons.clear()
	for p in Skills.tree(k):
		var id: String = p["id"]
		var b := Button.new()
		b.size = PERK_SIZE
		b.position = _cell(p)
		b.add_theme_font_size_override("font_size", 16)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): _pick(id))
		_tree.add_child(b)
		_perk_buttons[id] = b
		# Show the first perk you can learn, else the first one.
		if picked == "" or (Skills.why_not(id) == "" and Skills.why_not(picked) != ""):
			picked = id
	_empty.visible = _perk_buttons.is_empty()
	refresh()


## Grid cell of a perk: col 0-2 across, row 0-3 down.
func _cell(p: Dictionary) -> Vector2:
	return Vector2(clampi(int(p["col"]), 0, 2) * COL_W + 4, clampi(int(p["row"]), 0, 3) * ROW_H + 6)


func _pick(id: String) -> void:
	picked = id
	refresh()


func refresh() -> void:
	var s: Dictionary = Game.skills
	_level.text = "Level %d" % s["level"]
	var lp := Skills.level_progress()
	_xp.max_value = lp[1]
	_xp.value = lp[0]
	_xp_text.text = "%d / %d XP to level %d" % [lp[0], lp[1], int(s["level"]) + 1]
	_sp.text = "SP %d  (any tree)" % s["sp"]
	for k in Skills.SKILLS:
		var b: Button = _tabs[k]
		var pts := int(s["points"][k])
		b.text = "%s %d%s" % [Skills.NAMES[k], Skills.skill_level(k), "  ★%d" % pts if pts > 0 else ""]
		var on: bool = k == skill
		var c: Color = SKILL_COLORS[k]
		b.add_theme_stylebox_override("normal", box.call(c if on else Color("#fffaf0"), c.darkened(0.4), 3 if on else 2, 8, 6))
		b.add_theme_stylebox_override("hover", box.call(c.lightened(0.3), c.darkened(0.4), 3, 8, 6))
	var sk: Dictionary = s["skills"][skill]
	var lvl := int(sk["level"])
	_skill_xp.add_theme_stylebox_override("fill", box.call(SKILL_COLORS[skill], Color.TRANSPARENT, 0, 6, 0))
	if lvl >= Skills.MAX_SKILL:
		_skill_xp.max_value = 1
		_skill_xp.value = 1
		_skill_text.text = "%s %d (max)" % [Skills.NAMES[skill], lvl]
	else:
		_skill_xp.max_value = Skills.skill_need(lvl)
		_skill_xp.value = int(sk["xp"])
		_skill_text.text = "%d / %d to %s %d" % [sk["xp"], Skills.skill_need(lvl), Skills.NAMES[skill].to_lower(), lvl + 1]
	var tf = load(Skills.TREE_FILES[skill])
	_hint.text = "%s  %s points: %d" % [String(tf.HINT) if tf else "", Skills.NAMES[skill], s["points"][skill]]
	for id in _perk_buttons:
		var b: Button = _perk_buttons[id]
		var p := Skills.perk(id)
		var why := Skills.why_not(id)
		var learned := Skills.has(id)
		var maxed := Skills.rank(id) >= int(p["ranks"])
		var sub := "Lv %d · %d pt" % [p["min_level"], p["cost"]]
		if int(p["ranks"]) > 1:
			sub = "%d/%d · %s" % [Skills.rank(id), p["ranks"], "max" if maxed else sub]
		elif learned:
			sub = "Learned"
		b.text = "%s\n%s" % [p["name"], sub]
		var bg := LEARNED if learned else (Color("#fffaf0") if why == "" else Color("#cbbfa6"))
		var border := ACCENT if id == picked else (Color("#2f6b2a") if learned else Color("#6b4423"))
		var st: StyleBoxFlat = box.call(bg, border, 4 if id == picked else 2, 10, 6)
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, st)
		b.add_theme_color_override("font_color", INK if learned or why == "" else Color("#6d6152"))
		b.add_theme_color_override("font_hover_color", INK)
	_learn.visible = picked != ""
	if picked == "":
		_d_name.text = Skills.NAMES[skill]
		_d_desc.text = ""
		_d_status.text = ""
		_tree.queue_redraw()
		return
	var dp := Skills.perk(picked)
	var rk := Skills.rank(picked)
	_d_name.text = dp["name"] + ("  (%d/%d)" % [rk, dp["ranks"]] if int(dp["ranks"]) > 1 else "")
	_d_desc.text = dp["desc"]
	var why := Skills.why_not(picked)
	_d_status.text = "Learned." if rk >= int(dp["ranks"]) else \
		"Needs %s level %d. Costs %d point%s (%s points first, then SP)." % [Skills.NAMES[dp["skill"]], dp["min_level"], dp["cost"],
		"" if int(dp["cost"]) == 1 else "s", Skills.NAMES[dp["skill"]].to_lower()]
	_learn.disabled = why != ""
	_learn.text = ("Learn %s" if rk == 0 else "Rank up %s") % dp["name"] if why == "" else why
	_tree.queue_redraw()


func _draw_links() -> void:
	for p in Skills.tree(skill):
		for r in p["requires"]:
			var q := Skills.perk(r)
			if q.is_empty():
				continue
			var a := _cell(q) + PERK_SIZE / 2
			var b := _cell(p) + PERK_SIZE / 2
			var on: bool = Skills.has(r)
			_tree.draw_line(a, b, LEARNED if on else Color("#8a7a66"), 5.0 if on else 3.0, true)
