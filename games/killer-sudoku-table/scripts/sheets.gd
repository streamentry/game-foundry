extends RefCounted
## Killer Sudoku Table sheets: the "?" help sheet (rules in three drawn steps, a key to every
## mark, and "Why?" for the last hint), the menu, the journey picker and the solved sheet.

const R = preload("res://scripts/rules.gd")
const J = preload("res://scripts/journey.gd")
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Icons = preload("res://scripts/icons.gd")

const NO_HINT := "No hint used yet."

var host = null
var help_root: Control = null
var help_return: Control = null


## A small drawn picture (icon or mini-board) from icons.gd.
class Art extends Control:
	var kind := ""
	var font: Font = null

	func _draw() -> void:
		Icons.draw(self, kind, Rect2(Vector2.ZERO, size), font, P.INK, P.VIOLET)


## A journey button: the board number, a tick when solved, a heavier frame on the open board.
class BoardBtn extends Button:
	var done := false
	var current := false

	func _draw() -> void:
		if done:
			Icons.draw(self, "done", Rect2(Vector2(size.x - 20, 2), Vector2(18, 18)), null, P.INK, P.VIOLET)
		if current:
			draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), P.VIOLET_DEEP, false, 2.5)


func _init(h) -> void:
	host = h


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_root = null


func _sheet(scrollable: bool = true, frac: float = 0.82, cap: float = 700.0) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.08, 0.12, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.PAPER, 18, P.LINE, 1, P.SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 10
	panel.offset_right = -10
	panel.offset_bottom = -10
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if scrollable:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(0, minf(host.get_viewport_rect().size.y * frac, cap))
		panel.add_child(sc)
		sc.add_child(v)
	else:
		panel.add_child(v)
	if not host.motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	var b: Button
	if primary:
		b = host.primary_button(text, text)
	else:
		b = Button.new()
		b.text = text
		b.accessibility_name = text
		b.custom_minimum_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Look.dress(b, {"normal": Look.key(P.PAPER_DEEP, 12, P.INK_SOFT, 3),
			"hover": Look.key(P.CELL, 12, P.INK, 3), "pressed": Look.box(P.VIOLET, 12, P.VIOLET_DEEP, 1),
			"focus": Look.focus_ring(P.INK, 12), "ink": P.INK}, host.f_ui_bold, 18)
		b.add_theme_color_override("font_pressed_color", P.ON_VIOLET)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _close_and_return() -> void:
	var back := help_return
	help_return = null
	close_sheets()
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus()


func _heading(v: Control, text: String, size: int = 22) -> Label:
	return Look.label(v, text, host.f_title, size, P.INK)


func _text(v: Control, text: String, size: int = 18, color: Color = P.INK) -> Label:
	var l := Look.label(v, text, host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _art(kind: String, dims: Vector2) -> Art:
	var a := Art.new()
	a.kind = kind
	a.font = host.f_num
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a


func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	help_root = v
	v.name = "HelpSheet"
	_heading(v, "How to play", 28)
	_step(v, 1, "Fill the grid so each row, column and 3 by 3 box holds 1 to 9 once.", _art("step_box", Vector2(110, 96)))
	_step(v, 2, "Each dashed group adds up to the small number in its corner. No repeats inside a group.", _art("step_cage", Vector2(220, 88)))
	_step(v, 3, "Tap a square, then a number. Notes lets you pencil in maybes.", _art("step_tap", Vector2(220, 70)))
	_heading(v, "Key")
	_key(v, _art("cage", Vector2(56, 56)), "Dashed outline with a number: a group and its total")
	_key(v, _art("selected", Vector2(56, 56)), "Yellow square with a heavy frame: the one you are on")
	_key(v, _art("peers", Vector2(56, 56)), "Tinted row, column and box of that square")
	_key(v, _art("same", Vector2(56, 56)), "Ring: another square with the same number")
	_key(v, _art("notes", Vector2(56, 56)), "Small numbers: your pencil notes")
	_key(v, _art("wrong", Vector2(56, 56)), "Slash and red: a number that does not fit (Check as I go)")
	_key(v, _art("hint", Vector2(56, 56)), "Double frame with lit squares: where the hint points")
	_key(v, _art("bulb", Vector2(56, 56)), "Hint: lights the next square. Tap again to fill it")
	_key(v, _art("pencil", Vector2(56, 56)), "Notes: numbers go in as pencil notes while it is on")
	_key(v, _art("undo", Vector2(56, 56)), "Undo and Redo: step back and forward through your moves")
	_key(v, _art("erase", Vector2(56, 56)), "Erase: clears the number and notes in the square")
	_heading(v, "Why?")
	var why := Look.label(v, host.why_text if host.why_text != "" else NO_HINT, host.f_ui, 18, P.INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, "Close", _close_and_return, true)
	close.accessibility_name = "Close"
	_focus_later(close)


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, P.VIOLET)
	num.custom_minimum_size.x = 22
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	var l := _text(col, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if art != null:
		art.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(art)


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	help_return = host.menu_btn
	var v := _sheet()
	_heading(v, "Killer Sudoku Table", 28)
	Look.label(v, "Solved %d of %d boards" % [_journey_solved(), J.COUNT], host.f_ui_bold, 18, P.INK)
	_button(v, "Boards", func() -> void: open_boards())
	v.add_child(_switch("CheckAsYouGoToggle", "Check as I go", host.check_go, func(on: bool) -> void:
		host.check_go = on
		host.persist()
		host.render()))
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_button(v, "Start this board again", func() -> void: host.restart_board())
	_text(v, "A wrong number is slashed at once when Check as I go is on.", 16, P.INK_SOFT)
	_text(v, "No ads, no account, no tracking. Plays offline.", 16, P.INK_SOFT)
	_button(v, "Close", _close_and_return, true)


func _journey_solved() -> int:
	var n := 0
	for k in host.solved:
		if int(k) <= J.COUNT:
			n += 1
	return n


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", P.INK)
	b.custom_minimum_size.y = 48
	Look.dress_switch(b, P.VIOLET, Color("#8F8C84"), P.CELL)
	b.toggled.connect(cb)
	return b


# ── journey picker ──────────────────────────────────────────────────────────
func open_boards() -> void:
	help_return = host.menu_btn
	var v := _sheet(true, 0.86, 720.0)
	_heading(v, "Journey", 28)
	Look.label(v, "Solved %d of %d" % [_journey_solved(), J.COUNT], host.f_ui_bold, 18, P.INK_SOFT)
	for tier in 3:
		_heading(v, R.DIFFS[tier], 20)
		var grid := GridContainer.new()
		grid.columns = 6
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		v.add_child(grid)
		for j in J.PER_TIER:
			var n := tier * J.PER_TIER + j + 1
			var b := BoardBtn.new()
			b.text = str(n)
			b.accessibility_name = "Board %d, %s%s" % [n, R.DIFFS[tier], ", solved" if host.solved.has(n) else ""]
			b.custom_minimum_size = Vector2(44, 48)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.done = host.solved.has(n)
			b.current = n == host.board_no
			Look.dress(b, {"normal": Look.key(P.CELL if not b.done else P.VIOLET_TINT, 10, P.INK_SOFT, 3),
				"hover": Look.key(P.HILITE_SOFT, 10, P.INK, 3), "pressed": Look.box(P.VIOLET, 10, P.VIOLET_DEEP, 1),
				"focus": Look.focus_ring(P.INK, 10), "ink": P.INK}, host.f_num, 20)
			b.add_theme_color_override("font_pressed_color", P.ON_VIOLET)
			b.pressed.connect(func() -> void:
				host.motion.press(b)
				host.goto_board(n))
			grid.add_child(b)
	_button(v, "Close", _close_and_return, true)


# ── solved ──────────────────────────────────────────────────────────────────
func show_solved() -> void:
	if not host.is_done():
		return
	var v := _sheet(true, 0.8, 520.0)
	var seal := _art("seal", Vector2(96, 96))
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(seal)
	var title := Look.label(v, "Board %d solved" % host.board_no, host.f_title, 28, P.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	var sub := Look.label(v, "%s · %d of %d solved" % [J.diff_name(host.board_no), _journey_solved(), J.COUNT], host.f_ui_bold, 18, P.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, true)
	sub.accessibility_name = sub.text
	var nx := _button(v, "Next board", func() -> void: host.next_board(), true)
	_focus_later(nx)
	_button(v, "Boards", func() -> void: open_boards())
	_button(v, "View the board", close_sheets)
	if not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.get_global_rect().get_center(), [P.VIOLET, P.HILITE, P.INK, P.CELL])
	Feedback.play("solve", host)
