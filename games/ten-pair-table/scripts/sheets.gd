extends RefCounted
## Ten Pair Table sheets: the "?" help sheet (rules in three illustrated steps, a key to every
## mark, and "Why?" for the last hint), the menu and the board-cleared sheet.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Tile = preload("res://scripts/tile.gd")
const Pips = preload("res://scripts/pips.gd")

const PAPER := Color("#F6EEDF")
const INK := Color("#2B2623")
const SOFT_INK := Color("#5E5249")
const ACCENT_INK := Color("#7A4F08")
const SAFFRON := Color("#F0B13A")
const SAFFRON_EDGE := Color("#8A5E10")
const LINE := Color("#DCCFBA")
const SHADOW := Color(0, 0, 0, 0.4)
const NO_HINT := "No hint used yet."
const MINI := Vector2(44, 52)
const SMALL := Vector2(38, 46)

var host = null
var help_root: Control = null
var help_return: Control = null


## A small diagram: a field of dots with a row, a column and a diagonal pair marked.
class _LineArt extends Control:
	const GAP := 30.0

	func _init() -> void:
		custom_minimum_size = Vector2(GAP * 6 + 14, GAP * 3 + 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessibility_name = "A row, a column and a diagonal, each joining two tiles"

	func _p(c: int, r: int) -> Vector2:
		return Vector2(8 + c * GAP, 8 + r * GAP)

	func _draw() -> void:
		for r in 4:
			for c in 7:
				draw_circle(_p(c, r), 2.6, Color("#B9A98F"))
		var ink := Color("#2B2623")
		var hot := Color("#F0B13A")
		for pair in [[Vector2i(0, 0), Vector2i(2, 0)], [Vector2i(4, 0), Vector2i(4, 3)], [Vector2i(5, 1), Vector2i(6, 2)]]:
			var a := _p(pair[0].x, pair[0].y)
			var b := _p(pair[1].x, pair[1].y)
			draw_line(a, b, hot, 5.0, true)
			for e in [a, b]:
				draw_circle(e, 7.5, hot)
				draw_arc(e, 7.5, 0, TAU, 20, ink, 2.0, true)


func _init(h) -> void:
	host = h


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_root = null


func _sheet(scrollable: bool = true, frac: float = 0.72, cap: float = 660.0) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.04, 0.03, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(PAPER, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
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
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := SAFFRON if primary else Color("#EBDFCB")
	Look.dress(b, {"normal": Look.key(fill, 12, SAFFRON_EDGE if primary else Color("#A38F73"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(SAFFRON, 12, SAFFRON_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _close_and_return() -> void:
	var back := help_return
	help_return = null
	close_sheets()
	host.render()
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus()


func _heading(v: Control, text: String, size: int = 22) -> Label:
	return Look.label(v, text, host.f_title, size, INK)


func _text(v: Control, text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Look.label(v, text, host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _row(sep: int = 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	return row


func _mini(value: int, lifted: bool = false, hinted: bool = false, small: bool = false) -> Tile:
	var t := Tile.new()
	t.setup(value, host.look)
	t.custom_minimum_size = SMALL if small else MINI
	t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	t.lifted = lifted
	t.hinted = hinted
	t.focus_mode = Control.FOCUS_NONE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _sign(text: String, a11y: String) -> Label:
	var l := Look.label(null, text, host.f_title, 28, ACCENT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.custom_minimum_size = Vector2(24, 0)
	l.accessibility_name = a11y
	return l


func _pips(left: int, spare: bool) -> Pips:
	var p := Pips.new()
	p.setup(R.ADDS_MAX, SAFFRON, SOFT_INK, INK)
	p.set_state(left, spare)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return p


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	help_root = v
	v.name = "HelpSheet"
	_heading(v, "How to play", 28)
	_step(v, 1, "Tap a tile, then a second one. They clear when they are equal, or add up to 10.", _illus_match())
	_step(v, 2, "The two tiles must see each other along a row, a column or a diagonal. Cleared gaps do not block.", _LineArt.new())
	_step(v, 3, "Stuck? Add rows copies every tile left onto the end. Clear the whole board to finish.", _illus_add())
	_heading(v, "Key")
	_key(v, _mini(6), "Tile: a digit and that many dots")
	_key(v, _mini(4, true), "Picked tile: raised, with a notch. Tap a match")
	_key(v, _mini(8, false, true), "Hint outline: dashed ring on the pair to try")
	_key(v, _slot(), "Empty slot: a cleared tile. Lines pass through it")
	_key(v, _pips(4, true), "Add left: a filled circle. A ring is an add used")
	_key(v, _spare_icon(), "Spare add: a diamond, free once when no pair is left")
	_heading(v, "Why?")
	var why := Look.label(v, host.why_text if host.why_text != "" else NO_HINT, host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, "Close", _close_and_return, true)
	close.accessibility_name = "Close"
	_focus_later(close)


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_title, 30, ACCENT_INK)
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


func _illus_match() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var one := _row(4)
	one.add_child(_mini(5, false, false, true))
	one.add_child(_sign("=", "equals"))
	one.add_child(_mini(5, false, false, true))
	col.add_child(one)
	var two := _row(4)
	two.add_child(_mini(3, false, false, true))
	two.add_child(_sign("+", "plus"))
	two.add_child(_mini(7, false, false, true))
	two.add_child(_sign("= 10", "makes 10"))
	col.add_child(two)
	return col


func _illus_add() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	var row := _row(4)
	for v in [3, 8]:
		row.add_child(_mini(v, false, false, true))
	row.add_child(_sign("→", "becomes"))
	for v in [3, 8, 3, 8]:
		row.add_child(_mini(v, false, false, true))
	col.add_child(row)
	col.add_child(_pips(3, true))
	return col


func _slot() -> Control:
	var c := Control.new()
	c.custom_minimum_size = MINI
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#2B2623")
		sb.border_color = Color("#8C7D6E")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(9)
		c.draw_style_box(sb, Rect2(Vector2.ZERO, MINI).grow(-2)))
	return c


func _spare_icon() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(28, 28)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var d := Vector2(14, 14)
		var pts := PackedVector2Array([d + Vector2(0, -11), d + Vector2(10, 0), d + Vector2(0, 11), d + Vector2(-10, 0)])
		c.draw_colored_polygon(pts, SAFFRON)
		pts.append(pts[0])
		c.draw_polyline(pts, INK, 1.8, true))
	return c


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := _row(12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(112, 56)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	help_return = host.menu_btn
	var v := _sheet()
	_heading(v, "Ten Pair", 28)
	if host.boards_cleared > 0:
		Look.label(v, "Boards cleared %d" % host.boards_cleared, host.f_ui_bold, 18, INK)
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_button(v, "Next board", func() -> void:
		close_sheets()
		host.next_board())
	_button(v, "Start this board again", func() -> void:
		close_sheets()
		host.start_board(host.board_no))
	_text(v, "Clear tiles that are equal or add up to 10. You get four adds a board, and a spare when stuck.", 16, SOFT_INK)
	_text(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", 16, SOFT_INK)
	_button(v, "Close", _close_and_return, true)


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK)
	b.custom_minimum_size.y = 48
	Look.dress_switch(b, ACCENT_INK, Color("#9C8E80"), PAPER)
	b.toggled.connect(cb)
	return b


# ── board cleared ───────────────────────────────────────────────────────────
func show_win() -> void:
	if not R.won(host.st):
		return
	var v := _sheet(false)
	var title := Look.label(v, "Board cleared", host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	var pairs := 0
	for m in host.st["moves"]:
		if m[0] >= 0:
			pairs += 1
	var big := Look.label(v, "Board %d" % host.board_no, host.f_title, 40, ACCENT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	big.accessibility_name = big.text
	var line := Look.label(v, "%d pairs · %d of %d adds used" % [pairs, host.st["adds"], R.ADDS_MAX], host.f_ui_bold, 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	line.accessibility_name = line.text
	var nx := _button(v, "Next board", func() -> void:
		close_sheets()
		host.next_board(), true)
	_focus_later(nx)
	_button(v, "Play this board again", func() -> void:
		close_sheets()
		host.start_board(host.board_no))
	_button(v, "View the table", func() -> void:
		close_sheets()
		host.render())
	if not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [SAFFRON, Color("#8DB39A"), Color("#F5EBDD")])
	Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
