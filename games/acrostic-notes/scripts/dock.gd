extends PanelContainer
## Docked clue bar, letter keyboard and action row for Acrostic Notes.
## Presentation only: main.gd owns state and rules. The dock emits intent signals
## and draws whatever show_state() gives it. Stack, top to bottom:
##   clue bar   ‹ | selected clue + its answer slots (typing target) | ›
##   keyboard   four rows, Back on the last row
##   actions    Undo · Clear · Hint · Check
## While coaching, the clue bar's slot shows the coach line and a Got it button.

const Look = preload("res://scripts/kit/skin.gd")

signal typed(letter: String)   # "" means Back
signal undo_pressed
signal clear_pressed
signal hint_pressed
signal check_pressed
signal coach_ok_pressed
signal step_pressed(direction: int)
signal slot_pressed(letter: int)

# Tokens mirror main.gd (DESIGN.md §Visual system).
const CARD := Color("#FFFAF6")
const PLUM := Color("#3F2342")
const BLUSH := Color("#EBC9C0")
const LINEN := Color("#F4ECE6")
const RULE := Color("#D9C6C2")
const MUTED := Color("#6E5A6C")
const SHADOW := Color(0.25, 0.13, 0.26, 0.16)
const ROWS := ["ABCDEFG", "HIJKLMN", "OPQRSTU", "VWXYZ"]
const KEY_H := 44
const BAR_BUTTON := 48
const SLOT_W := 22
const SLOT_H := 32

var motion  # Motion, shared with main.gd so presses share one tween owner
var f_serif: Font
var f_ui: Font
var f_ui_bold: Font

var bar_row: HBoxContainer
var prev_btn: Button
var next_btn: Button
var coach_ok: Button
var clue_label: Label
var slot_box: HBoxContainer
var slot_cells: Array = []
var slot_letters: Array = []
var key_buttons: Dictionary = {}
var back_key: Button
var undo_btn: Button
var clear_btn: Button
var hint_btn: Button
var check_btn: Button


## Call once before add_child(). `shared_motion` is main's Motion; fonts map serif/ui/ui_bold.
func setup(shared_motion, fonts: Dictionary) -> void:
	motion = shared_motion
	f_serif = fonts["serif"]
	f_ui = fonts["ui"]
	f_ui_bold = fonts["ui_bold"]
	_build()


## Draws one state. Keys: done, coaching, coach, letter, clue, answer_len, typed (String),
## bad (Array of letter indexes), cursor (optional, -1 for none), can_step, can_undo, can_edit, clue_done (optional, default false).
func show_state(s: Dictionary) -> void:
	var coaching: bool = s["coaching"]
	prev_btn.visible = not coaching
	next_btn.visible = not coaching
	coach_ok.visible = coaching
	prev_btn.disabled = not s["can_step"]
	next_btn.disabled = not s["can_step"]
	clue_label.text = s["coach"] if coaching else "%s  %s (%d)" % [s["letter"], s["clue"], s["answer_len"]]
	clue_label.add_theme_font_override("font", f_ui if coaching else f_ui_bold)
	_fit_slots(int(s["answer_len"]))
	var typed: String = s["typed"]
	var bad: Array = s["bad"]
	for j in slot_letters.size():
		var ch := typed.substr(j, 1).strip_edges()
		var is_bad := j in bad
		(slot_letters[j] as Label).text = ch
		(slot_cells[j] as PanelContainer).add_theme_stylebox_override("panel",
			_slot_box(PLUM if (ch != "" or is_bad) else MUTED, 4 if is_bad else 2, j == int(s.get("cursor", -1))))
	var edit: bool = s["can_edit"]
	var has_text: bool = typed.strip_edges() != ""
	for c in key_buttons:
		(key_buttons[c] as Button).disabled = not edit
	back_key.disabled = not edit
	clear_btn.disabled = not (edit and has_text)
	check_btn.disabled = not (edit and has_text)
	hint_btn.disabled = not s["can_edit"] or s.get("clue_done", false)
	undo_btn.disabled = not s["can_undo"]


func _build() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = CARD
	sb.corner_radius_top_left = 18
	sb.corner_radius_top_right = 18
	sb.shadow_color = SHADOW
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, -4)
	sb.border_width_top = 1
	sb.border_color = RULE
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", sb)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	_build_clue_bar(v)
	_build_keyboard(v)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	v.add_child(actions)
	undo_btn = _pill(actions, "Undo", undo_pressed.emit, false)
	clear_btn = _pill(actions, "Clear", clear_pressed.emit, false)
	hint_btn = _pill(actions, "Hint", hint_pressed.emit, false)
	hint_btn.accessibility_name = "Hint: reveal one letter"
	check_btn = _pill(actions, "Check", check_pressed.emit, true)


func _build_clue_bar(parent: Node) -> void:
	bar_row = HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 8)
	parent.add_child(bar_row)
	prev_btn = _bar_button("‹", "Previous clue", step_pressed.emit.bind(-1))
	bar_row.add_child(prev_btn)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 4)
	bar_row.add_child(mid)
	clue_label = Label.new()
	clue_label.add_theme_font_override("font", f_ui_bold)
	clue_label.add_theme_font_size_override("font_size", 16)
	clue_label.add_theme_color_override("font_color", PLUM)
	clue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(clue_label)
	# Answer slots and, while coaching, the Got it button share one row under the text.
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 8)
	mid.add_child(strip)
	slot_box = HBoxContainer.new()
	slot_box.add_theme_constant_override("separation", 3)
	slot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(slot_box)
	coach_ok = _pill(strip, "Got it", coach_ok_pressed.emit, false)
	coach_ok.custom_minimum_size = Vector2(84, BAR_BUTTON)
	coach_ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	coach_ok.visible = false
	next_btn = _bar_button("›", "Next clue", step_pressed.emit.bind(1))
	bar_row.add_child(next_btn)


func _build_keyboard(parent: Node) -> void:
	var keyboard := VBoxContainer.new()
	keyboard.add_theme_constant_override("separation", 4)
	parent.add_child(keyboard)
	for r in ROWS.size():
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		keyboard.add_child(line)
		for c in ROWS[r]:
			key_buttons[c] = _key(line, c, typed.emit.bind(c), 1.0)
		if r == ROWS.size() - 1:
			back_key = _key(line, "Back", typed.emit.bind(""), 2.0)
			back_key.accessibility_name = "Backspace"


## Rebuilds the answer slots only when the clue's length changes.
func _fit_slots(n: int) -> void:
	if slot_cells.size() == n:
		return
	for c in slot_box.get_children():
		slot_box.remove_child(c)
		c.queue_free()
	slot_cells.clear()
	slot_letters.clear()
	for j in n:
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(SLOT_W, SLOT_H)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.gui_input.connect(func(e: InputEvent) -> void:
			if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) \
					or (e is InputEventScreenTouch and e.pressed):
				slot_pressed.emit(j))
		var letter := Label.new()
		letter.add_theme_font_override("font", f_serif)
		letter.add_theme_font_size_override("font_size", 22)
		letter.add_theme_color_override("font_color", PLUM)
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(letter)
		slot_box.add_child(cell)
		slot_cells.append(cell)
		slot_letters.append(letter)


func _slot_box(edge: Color, width: int, here: bool) -> StyleBoxFlat:
	var s := _underline(edge, width)
	if here:
		s.bg_color = BLUSH
		s.set_border_width_all(2)
		s.border_color = PLUM
	return s


func _underline(edge: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_color = edge
	s.border_width_bottom = width
	s.set_corner_radius_all(4)
	s.set_content_margin_all(0)
	return s


func _key(parent: Node, text: String, cb: Callable, ratio: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, KEY_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = ratio
	Look.dress(b, {"normal": _keycap(CARD, RULE, 3), "hover": _keycap(Color.WHITE, MUTED, 3),
		"pressed": _keycap(BLUSH, PLUM, 1), "disabled": _keycap(LINEN.darkened(0.04), RULE, 1),
		"focus": Look.focus_ring(PLUM, 10), "ink": PLUM, "ink_disabled": MUTED}, f_ui_bold, 22 if ratio == 1.0 else 17)
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


## Key surface with no side padding, so a 7-key row fits 375 pt even at Larger text.
func _keycap(fill: Color, edge: Color, lip: int) -> StyleBoxFlat:
	var s := Look.box(fill, 10, edge, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(0, 4, 0, 4))
	s.border_width_bottom = lip
	return s


func _bar_button(text: String, a11y: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(BAR_BUTTON, BAR_BUTTON)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Look.dress(b, {"normal": Look.key(CARD, 12, RULE, 2), "hover": Look.key(Color.WHITE, 12, MUTED, 2),
		"pressed": Look.box(BLUSH, 12, PLUM, 1), "disabled": Look.box(LINEN.darkened(0.04), 12, RULE, 1),
		"focus": Look.focus_ring(PLUM, 12), "ink": PLUM, "ink_disabled": MUTED}, f_ui_bold, 26)
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	return b


func _pill(parent: Node, text: String, cb: Callable, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := PLUM if primary else CARD
	var ink := CARD if primary else PLUM
	var pressed := Look.box(PLUM.lightened(0.2), 12, PLUM, 1) if primary else Look.box(BLUSH, 12, PLUM, 1)
	Look.dress(b, {"normal": Look.key(fill, 12, PLUM, 2), "hover": Look.key(fill.lightened(0.14), 12, PLUM, 2),
		"pressed": pressed, "disabled": Look.box(LINEN.darkened(0.04), 12, RULE, 1),
		"focus": Look.focus_ring(PLUM, 12), "ink": ink, "ink_disabled": MUTED}, f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	parent.add_child(b)
	return b
