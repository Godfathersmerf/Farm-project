## All on-screen UI, built in code: top bar, hotbar, bag, toast, the dialog box
## (used for villagers, the shop, bed and day summaries) and the villagers' memory panel.
extends CanvasLayer

signal slot_clicked(i: int)
signal text_submitted(text: String)

const PAPER := Color("#f6ecd2")
const PAPER_INK := Color("#3a2a1c")
const WOOD := Color("#6b4423")
const BAR_BG := Color(0.09, 0.19, 0.13, 0.88)
const ACCENT := Color("#f0a23a")

var _top_labels := {}
var _energy: ProgressBar
var _slots: Array[Button] = []
var _slot_box: HBoxContainer
var _slot_ids := ""  # which slots the hotbar was built for; it is rebuilt when the season changes them
var _bag := {}
var _bag_box: HBoxContainer
var _fish_label: Label
var _fish_icon: TextureRect
var _finds: Array = []  # [icon, label]: stone, ore and finds from the mine, counted together
var _toast: PanelContainer
var _toast_label: Label
var _toast_timer := 0.0
var _dlg: PanelContainer
var _dlg_box: VBoxContainer
var _dlg_head: HBoxContainer
var _dlg_title: Label
var _dlg_hearts: Label
var _portrait: TextureRect
var _dlg_text: RichTextLabel
var _dlg_choices: HFlowContainer
var _dlg_input_row: HBoxContainer
var _dlg_input: LineEdit
var _thinking: Label
var _choices: Array = []
var _mem_panel: PanelContainer
var _mem_text: RichTextLabel
var ai_status := "AI: off"
var _who := "juniper"      # villager shown in the dialog
var mem_who := "juniper"   # villager shown in the memory panel (M cycles)
var _portraits := {}
var skills: SkillsScreen  # skills_screen.gd: levels and perk trees (K)
var _lv_button: Button
var _banner: PanelContainer
var _banner_label: Label
var _banner_timer := 0.0


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	_build_top(root)
	_build_bottom(root)
	_build_toast(root)
	_build_dialog(root)
	_build_memory(root)
	_build_skills(root)
	Game.changed.connect(refresh)
	Game.toast.connect(toast)
	refresh()


func _process(delta: float) -> void:
	_update_banner(delta)
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast.visible = false


# ---------- building ----------

func _box(bg: Color, border: Color = Color.TRANSPARENT, bw := 0, radius := 8, pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	t.set_color("font_color", "Label", Color("#f6ecd2"))
	t.set_stylebox("panel", "PanelContainer", _box(BAR_BG))
	t.set_stylebox("normal", "Button", _box(Color("#fffaf0"), WOOD, 2, 8, 8))
	t.set_stylebox("hover", "Button", _box(Color("#ffe2b0"), WOOD, 2, 8, 8))
	t.set_stylebox("pressed", "Button", _box(Color("#ffd690"), WOOD, 2, 8, 8))
	t.set_stylebox("focus", "Button", _box(Color.TRANSPARENT, Color.WHITE, 2, 8, 8))
	t.set_stylebox("disabled", "Button", _box(Color("#e6dcc4"), Color("#b5a58a"), 2, 8, 8))
	t.set_color("font_color", "Button", PAPER_INK)
	t.set_color("font_hover_color", "Button", PAPER_INK)
	t.set_color("font_pressed_color", "Button", PAPER_INK)
	t.set_color("font_focus_color", "Button", PAPER_INK)
	t.set_color("font_disabled_color", "Button", Color("#8a7a66"))
	t.set_color("default_color", "RichTextLabel", PAPER_INK)
	return t


func _build_top(root: Control) -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.add_theme_stylebox_override("panel", _box(BAR_BG, Color.TRANSPARENT, 0, 0, 6))
	root.add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	bar.add_child(h)
	for k in ["day", "time", "weather", "gold"]:
		var l := Label.new()
		h.add_child(l)
		_top_labels[k] = l
	var el := Label.new()
	el.text = "Energy"
	h.add_child(el)
	_energy = ProgressBar.new()
	_energy.custom_minimum_size = Vector2(110, 18)
	_energy.show_percentage = false
	_energy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_energy.add_theme_stylebox_override("background", _box(Color("#0e1d14"), Color.TRANSPARENT, 0, 6, 0))
	_energy.add_theme_stylebox_override("fill", _box(Color("#7ed36a"), Color.TRANSPARENT, 0, 6, 0))
	h.add_child(_energy)
	for k in ["water", "goal"]:
		var l := Label.new()
		h.add_child(l)
		_top_labels[k] = l
	_lv_button = Button.new()  # level and unspent points; tap for the skills screen
	_lv_button.custom_minimum_size = Vector2(84, 30)
	_lv_button.focus_mode = Control.FOCUS_NONE
	_lv_button.add_theme_font_size_override("font_size", 16)
	_lv_button.pressed.connect(func(): toggle_skills())
	h.add_child(_lv_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)
	var ai := Label.new()
	ai.add_theme_font_size_override("font_size", 15)
	h.add_child(ai)
	_top_labels["ai"] = ai


func _build_bottom(root: Control) -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.add_theme_stylebox_override("panel", _box(BAR_BG, Color.TRANSPARENT, 0, 0, 6))
	root.add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	bar.add_child(h)
	_slot_box = HBoxContainer.new()
	_slot_box.add_theme_constant_override("separation", 6)
	h.add_child(_slot_box)
	_sync_slots()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)
	var bag := Label.new()
	bag.text = "Bag"
	h.add_child(bag)
	_bag_box = HBoxContainer.new()
	_bag_box.add_theme_constant_override("separation", 2)
	h.add_child(_bag_box)
	var bag_items := {}
	for c in Game.CROPS:
		bag_items[c] = "res://art/crops/%s_item.png" % c
	bag_items["wood"] = "res://art/ui/wood.png"
	for c in bag_items:
		var tr := TextureRect.new()
		tr.texture = load(bag_items[c])
		tr.custom_minimum_size = Vector2(28, 28)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.tooltip_text = Game.item_name(c)
		_bag_box.add_child(tr)
		var l := Label.new()
		_bag_box.add_child(l)
		_bag[c] = [tr, l]
	var ft := TextureRect.new()  # fish, all kinds counted together
	ft.texture = load("res://art/fish/carp.png")
	ft.custom_minimum_size = Vector2(28, 28)
	ft.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ft.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ft.tooltip_text = "Fish in your bag"
	_bag_box.add_child(ft)
	_fish_label = Label.new()
	_bag_box.add_child(_fish_label)
	_fish_icon = ft
	var fi := TextureRect.new()
	fi.texture = load("res://art/cave/copper.png")
	fi.custom_minimum_size = Vector2(28, 28)
	fi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fi.tooltip_text = "Stone, ore and finds in your bag"
	_bag_box.add_child(fi)
	var fl := Label.new()
	_bag_box.add_child(fl)
	_finds = [fi, fl]
	var help := Label.new()
	help.text = "  M memory · F2 AI"
	help.add_theme_font_size_override("font_size", 14)
	help.modulate = Color(1, 1, 1, 0.7)
	h.add_child(help)


## (Re)build the hotbar buttons from Game.SLOTS. The seed slots change with the season.
func _sync_slots() -> void:
	var ids: PackedStringArray = []
	for s in Game.SLOTS:
		ids.append(s["id"])
	var sig := ",".join(ids)
	if sig == _slot_ids:
		return
	_slot_ids = sig
	for b in _slots:
		b.queue_free()
	_slots.clear()
	var w := 76 if Game.SLOTS.size() <= 6 else 60
	for i in Game.SLOTS.size():
		var s: Dictionary = Game.SLOTS[i]
		var b := Button.new()
		b.icon = load("res://art/" + _slot_icon(s))
		b.expand_icon = true
		b.custom_minimum_size = Vector2(w, 52)
		b.tooltip_text = ("%d: %s" % [i + 1, s["name"]]) if i < 9 else s["name"]
		if s.has("crop") and not Game.in_season(s["crop"]):
			b.tooltip_text += " (grows in %s)" % Game.seasons_text(s["crop"])
			b.modulate = Color(1, 1, 1, 0.55)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func(): slot_clicked.emit(i))
		_slot_box.add_child(b)
		_slots.append(b)


func _slot_icon(s: Dictionary) -> String:
	if s.has("crop"):
		return "ui/seeds_%s.png" % s["crop"]
	return {"hoe": "ui/hoe.png", "can": "ui/watering_can.png"}.get(s["id"], "ui/%s.png" % s["id"])


func _build_toast(root: Control) -> void:
	_toast = PanelContainer.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position.y = 46
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_stylebox_override("panel", _box(Color(0.08, 0.12, 0.09, 0.9), Color.TRANSPARENT, 0, 8, 8))
	_toast_label = Label.new()
	_toast.add_child(_toast_label)
	_toast.visible = false
	root.add_child(_toast)


func _build_dialog(root: Control) -> void:
	var wrap := MarginContainer.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		wrap.add_theme_constant_override("margin_" + side, 12)
	wrap.add_theme_constant_override("margin_top", 50)
	wrap.add_theme_constant_override("margin_bottom", 80)
	root.add_child(wrap)
	_dlg_box = VBoxContainer.new()
	_dlg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(_dlg_box)
	_dlg = PanelContainer.new()
	_dlg.add_theme_stylebox_override("panel", _box(PAPER, WOOD, 3, 10, 14))
	_dlg.visible = false
	_dlg_box.add_child(_dlg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_dlg.add_child(v)
	_dlg_head = HBoxContainer.new()
	_dlg_head.add_theme_constant_override("separation", 10)
	v.add_child(_dlg_head)
	_portrait = TextureRect.new()
	_portrait.texture = _portrait_of("juniper")
	_portrait.custom_minimum_size = Vector2(48, 48)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dlg_head.add_child(_portrait)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 0)
	_dlg_head.add_child(nv)
	_dlg_title = Label.new()
	_dlg_title.add_theme_color_override("font_color", PAPER_INK)
	_dlg_title.add_theme_font_size_override("font_size", 22)
	nv.add_child(_dlg_title)
	_dlg_hearts = Label.new()
	_dlg_hearts.add_theme_color_override("font_color", Color("#d8434e"))
	nv.add_child(_dlg_hearts)
	_dlg_text = RichTextLabel.new()
	_dlg_text.bbcode_enabled = true
	_dlg_text.fit_content = true
	_dlg_text.scroll_active = false
	_dlg_text.add_theme_font_size_override("normal_font_size", 19)
	_dlg_text.add_theme_font_size_override("bold_font_size", 19)
	v.add_child(_dlg_text)
	_thinking = Label.new()
	_thinking.text = "Juniper is thinking..."
	_thinking.add_theme_color_override("font_color", Color("#8a6a4a"))
	_thinking.visible = false
	v.add_child(_thinking)
	_dlg_input_row = HBoxContainer.new()
	v.add_child(_dlg_input_row)
	_dlg_input = LineEdit.new()
	_dlg_input.placeholder_text = "Say something to Juniper, then press Enter"
	_dlg_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_input.max_length = 200
	_dlg_input.text_submitted.connect(func(t: String):
		if t.strip_edges() != "":
			_dlg_input.text = ""
			text_submitted.emit(t.strip_edges()))
	_dlg_input_row.add_child(_dlg_input)
	_dlg_choices = HFlowContainer.new()
	_dlg_choices.add_theme_constant_override("h_separation", 8)
	_dlg_choices.add_theme_constant_override("v_separation", 8)
	v.add_child(_dlg_choices)


func _build_memory(root: Control) -> void:
	_mem_panel = PanelContainer.new()
	_mem_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_mem_panel.offset_left = -330
	_mem_panel.offset_top = 44
	_mem_panel.offset_bottom = -72
	_mem_panel.add_theme_stylebox_override("panel", _box(Color(0.09, 0.19, 0.13, 0.94), Color.TRANSPARENT, 0, 10, 14))
	_mem_panel.visible = false
	root.add_child(_mem_panel)
	_mem_text = RichTextLabel.new()
	_mem_text.bbcode_enabled = true
	_mem_text.add_theme_color_override("default_color", Color("#f6ecd2"))
	_mem_text.add_theme_font_size_override("normal_font_size", 16)
	_mem_panel.add_child(_mem_text)


# ---------- updating ----------

func refresh() -> void:
	if _energy == null:
		return
	_top_labels["day"].text = "%s %d" % [Game.season_name(), Game.day_of_season()]
	_sync_slots()
	_top_labels["time"].text = Game.fmt_time()
	_top_labels["weather"].text = ("Snow" if Game.season() == "winter" else "Rain") if Game.rain else "Sunny"
	_top_labels["gold"].text = "%dg" % Game.gold
	_top_labels["water"].text = "Water %d/%d" % [Game.water, Game.max_water]
	_top_labels["goal"].text = "Goal %d/%d" % [Game.gold, Game.GOAL]
	_top_labels["ai"].text = ai_status
	if not Game.skills.is_empty():
		var pts := Skills.unspent()
		_lv_button.text = "Lv %d%s" % [Game.skills["level"], "  ★%d" % pts if pts > 0 else ""]
		_lv_button.add_theme_stylebox_override("normal", _box(ACCENT if pts > 0 else Color("#fffaf0"), WOOD, 2, 8, 4))
	_energy.max_value = Game.max_energy
	_energy.value = Game.energy
	for i in _slots.size():
		var s: Dictionary = Game.SLOTS[i]
		var b := _slots[i]
		if s.has("crop"):
			b.text = str(Game.inv[s["id"]])
		elif s["id"] == "can":
			b.text = str(Game.water)
		else:
			b.text = ""
		var on := i == Game.sel
		b.add_theme_stylebox_override("normal", _box(Color("#3c5e40") if on else Color("#2a4a36"), ACCENT if on else Color("#4c6b4f"), 3 if on else 2, 8, 6))
		b.add_theme_stylebox_override("hover", _box(Color("#46694a"), ACCENT if on else Color("#6b8a6e"), 3 if on else 2, 8, 6))
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
	for c in _bag:  # only what you're carrying (or this season's crops), so the bar fits
		var n: int = Game.inv[c]
		_bag[c][0].visible = n > 0
		_bag[c][1].visible = n > 0
		_bag[c][1].text = "%d " % n
	var fish: int = Fishing.bag_count(Game.fishing)
	_fish_icon.visible = fish > 0
	_fish_label.visible = fish > 0
	_fish_label.text = "%d " % fish
	var finds := Mine.bag_count()
	_finds[0].visible = finds > 0
	_finds[1].visible = finds > 0
	_finds[1].text = "%d " % finds
	_dlg_hearts.text = _hearts_text(_who)
	var mem := Game.memory_of(mem_who)
	var log: Array = Game.state_of(mem_who)["log"]
	var lines: PackedStringArray = ["[b]What %s remembers[/b]  [color=#d8434e]%s[/color]" % [Cast.display_name(mem_who), _hearts_text(mem_who)], ""]
	if log.is_empty():
		lines.append("Nothing yet. Go say hi.")
	for e in log:
		var col := "#9fd3f0" if e["kind"] == "heard" else "#f0a23a"
		lines.append("[color=%s]Day %d[/color]  %s" % [col, e["day"], _esc(e["text"])])
	if not mem.notes.is_empty():
		lines.append("")
		lines.append("[b]Notes the AI kept from chats[/b]")
		for n in mem.notes:
			lines.append("• " + _esc(n["text"]))
	lines.append("")
	lines.append("[i]Blue lines are gossip from other villagers. Press M for the next villager. The scripted lines and the AI both read this list; the AI never changes facts, money or items.[/i]")
	_mem_text.text = "\n".join(lines)


func set_ai_status(t: String) -> void:
	ai_status = t
	refresh()


func toast(t: String) -> void:
	_toast_label.text = t
	_toast.visible = true
	_toast.reset_size()
	_toast.position.x = (960 - _toast.size.x) / 2.0
	_toast_timer = 2.4


## M: Juniper -> Mira -> Bram -> Wren -> closed.
func toggle_memory() -> void:
	var all := Cast.everyone()
	if not _mem_panel.visible:
		mem_who = all[0]
		_mem_panel.visible = true
	else:
		var i := all.find(mem_who) + 1
		if i >= all.size():
			_mem_panel.visible = false
		else:
			mem_who = all[i]
	refresh()


func _hearts_text(id: String) -> String:
	var h := Game.hearts_of(id)
	return "♥".repeat(h) + "♡".repeat(5 - h)


func _portrait_of(id: String) -> AtlasTexture:
	if not _portraits.has(id):
		var at := AtlasTexture.new()
		at.atlas = load(Cast.FOLK[id]["sheet"] if Cast.FOLK.has(id) else "res://art/npcs/juniper_walk.png")
		at.region = Rect2(2, 0, 20, 20)  # the head of the 24x24 front-facing frame
		_portraits[id] = at
	return _portraits[id]


static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")


# ---------- dialog ----------

## opts: {npc: bool, who: villager id (default "juniper"), title: String, text: String (bbcode ok), center: bool,
##        input: bool, choices: [{label, fn: Callable, disabled, esc}]}
func show_dialog(opts: Dictionary) -> void:
	_choices = opts.get("choices", [])
	var is_npc: bool = opts.get("npc", false)
	_portrait.visible = is_npc
	_dlg_hearts.visible = is_npc
	_who = String(opts.get("who", "juniper"))
	var name := Cast.display_name(_who)
	_dlg_title.text = name if is_npc else String(opts.get("title", ""))
	if is_npc:
		_portrait.texture = _portrait_of(_who)
		_dlg_hearts.text = _hearts_text(_who)
		_thinking.text = "%s is thinking..." % name
		_dlg_input.placeholder_text = "Say something to %s, then press Enter" % name
	_dlg_text.text = String(opts.get("text", ""))
	_dlg_input_row.visible = opts.get("input", false)
	_thinking.visible = false
	_dlg_choices.visible = true
	for c in _dlg_choices.get_children():
		c.queue_free()
	for i in _choices.size():
		var ch: Dictionary = _choices[i]
		var b := Button.new()
		b.text = "%d  %s" % [i + 1, ch["label"]] if i < 9 else ch["label"]
		b.disabled = ch.get("disabled", false)
		b.custom_minimum_size = Vector2(0, 44)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(func(): pick(i))
		_dlg_choices.add_child(b)
	if opts.get("center", false):
		_dlg_box.alignment = BoxContainer.ALIGNMENT_CENTER
		_dlg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_dlg.custom_minimum_size = Vector2(560, 0)
	else:
		_dlg_box.alignment = BoxContainer.ALIGNMENT_END
		_dlg.size_flags_horizontal = Control.SIZE_FILL
		_dlg.custom_minimum_size = Vector2(0, 0)
	_dlg.visible = true
	if _dlg_input_row.visible:
		_dlg_input.grab_focus()
	Game.paused = true


func set_thinking(on: bool, label := "Juniper is thinking...") -> void:
	_thinking.text = label
	_thinking.visible = on
	_dlg_choices.visible = not on
	_dlg_input.editable = not on


func close_dialog() -> void:
	_dlg.visible = false
	_choices = []
	_dlg_input.release_focus()
	Game.paused = false


func is_open() -> bool:
	return _dlg.visible or skills_open()


# ---------- skills screen and level-up banner ----------

func _build_skills(root: Control) -> void:
	skills = SkillsScreen.new()
	root.add_child(skills)
	skills.build(_box)
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", _box(Color(0.2, 0.13, 0.05, 0.94), ACCENT, 3, 10, 10))
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 52
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	root.add_child(_banner)
	_banner_label = Label.new()
	_banner_label.add_theme_font_size_override("font_size", 22)
	_banner_label.add_theme_color_override("font_color", Color("#ffe08a"))
	_banner.add_child(_banner_label)


func skills_open() -> bool:
	return skills != null and skills.visible


## K or the Lv button. Doesn't open over a conversation.
func toggle_skills() -> void:
	if skills.visible:
		skills.close()
	elif not _dlg.visible:
		skills.open()


## Level-ups show one at a time in a gold banner under the top bar.
func _update_banner(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner.visible = false
		return
	if Game.skills.is_empty() or skills_open():
		return
	var t := Skills.pop_news()
	if t == "":
		return
	_banner_label.text = t
	_banner.visible = true
	_banner.reset_size()
	_banner.position.x = (960 - _banner.size.x) / 2.0
	_banner_timer = 2.6


func is_typing() -> bool:
	return _dlg.visible and _dlg_input_row.visible and _dlg_input.has_focus()


func pick(i: int) -> void:
	if i < 0 or i >= _choices.size() or _thinking.visible:
		return
	var ch: Dictionary = _choices[i]
	if ch.get("disabled", false):
		return
	(ch["fn"] as Callable).call()


func pick_escape() -> void:
	if skills_open():
		skills.close()
		return
	for i in _choices.size():
		if _choices[i].get("esc", false):
			pick(i)
			return


func choice_count() -> int:
	return _choices.size()
