extends RefCounted
## Chess Puzzles Table sheets: the "?" help sheet (the rules in three drawn steps, a key to
## every mark on the board, and "Why?" for the last hint), the menu, and the puzzle list.

const P = preload("res://scripts/puzzles.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const KeyIcon = preload("res://scripts/key_icon.gd")
const Daily = preload("res://scripts/daily.gd")

const SHEET := Color("#F4EDDC")
const INK := Color("#1B232C")
const SOFT_INK := Color("#46525E")
const LINE := Color("#D8CFBA")
const EMBER := Color("#E8663C")
const EMBER_EDGE := Color("#8F3A1C")
const SLATE := Color("#27323D")
const SECOND := Color("#E6DDC8")
const SHADOW := Color(0, 0, 0, 0.4)
const GOLD := Color("#F2C14E")
const NO_HINT := "No hint used yet."

var host = null
var help_root: Control = null
var help_return: Control = null


func _init(h) -> void:
	host = h


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_root = null


func is_open() -> bool:
	return host.sheet_layer.get_child_count() > 0


func _sheet(frac: float = 0.72, cap: float = 660.0) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.11, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(SHEET, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 10
	panel.offset_right = -10
	panel.offset_bottom = -10
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(host.get_viewport_rect().size.y * frac, cap))
	panel.add_child(sc)
	sc.add_child(v)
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
	var fill := EMBER if primary else SECOND
	Look.dress(b, {"normal": Look.key(fill, 12, EMBER_EDGE if primary else Color("#9C9078"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(EMBER, 12, EMBER_EDGE, 1),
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
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus()


func _heading(v: Control, text: String, size: int = 22) -> Label:
	return Look.label(v, text, host.f_title, size, INK)


func _text(v: Control, text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Look.label(v, text, host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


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
	_step(v, 1, "Tap one of your pieces. Dots show where it can go.", "step_pick")
	_step(v, 2, "Tap a dot to move. The computer replies on its own.", "step_move")
	_step(v, 3, "Checkmate the king, or win a piece with a fork.", "step_goal")
	_heading(v, "Key")
	_key(v, "selected", "Picked piece: the lit square")
	_key(v, "dot", "Dot: a square it can move to")
	_key(v, "ring", "Ring: a move that captures")
	_key(v, "last", "Gold squares: the last move")
	_key(v, "check", "Triangle: that king is in check")
	_key(v, "hint", "Lit frame: where the hint points")
	_key(v, "pips", "Diamonds: moves to make, ticked when made")
	_key(v, "tick", "Tick: a solved puzzle in the list")
	_heading(v, "Why?")
	var why := Look.label(v, host.why_text if host.why_text != "" else NO_HINT, host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, "Close", _close_and_return, true)
	close.accessibility_name = "Close"
	_focus_later(close)


func _step(v: VBoxContainer, n: int, text: String, art: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, EMBER_EDGE)
	num.custom_minimum_size.x = 22
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	var l := _text(col, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var icon := KeyIcon.new().setup(art)
	icon.accessibility_name = text
	col.add_child(icon)


func _key(v: VBoxContainer, kind: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(64, 56)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	holder.add_child(KeyIcon.new().setup(kind))
	row.add_child(holder)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	help_return = host.menu_btn
	var v := _sheet(0.6, 520.0)
	_heading(v, "Chess Puzzles Table", 28)
	Look.label(v, "Solved %d of %d" % [host.solved_count(), P.count()], host.f_ui_bold, 18, INK)
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.board.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_text(v, "Positions were composed for this game and checked by a solver. The computer's replies are fixed.", 16, SOFT_INK)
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
	Look.dress_switch(b, SLATE, Color("#8E9AA5"), SHEET)
	b.toggled.connect(cb)
	return b


# ── puzzle list ─────────────────────────────────────────────────────────────
func open_list() -> void:
	help_return = host.list_btn
	var v := _sheet(0.86, 700.0)
	v.name = "ListSheet"
	_heading(v, "Puzzles", 28)
	_today(v)
	for g in P.GROUPS.size():
		var idxs := P.group_indices(g)
		var done := 0
		for i in idxs:
			if host.is_solved(i):
				done += 1
		var complete: bool = done == idxs.size()
		var head_row := HBoxContainer.new()
		head_row.add_theme_constant_override("separation", 8)
		v.add_child(head_row)
		var head_text: String = P.GROUPS[g]["name"]
		if complete:
			head_text += " · %d of %d solved" % [done, idxs.size()]
		var head := Look.label(head_row, head_text, host.f_ui_bold, 18, INK)
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.accessibility_name = "%s, %d of %d solved%s" % [P.GROUPS[g]["name"], done, idxs.size(), ", complete" if complete else ""]
		if complete:
			head_row.add_child(_medal())
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		v.add_child(flow)
		for i in idxs:
			flow.add_child(_chip(i))
		_text(v, "%d of %d solved" % [done, idxs.size()], 16, SOFT_INK)
	var close := _button(v, "Close", _close_and_return, true)
	close.accessibility_name = "Close"


## The row above the groups: today's board by date, a tick when solved, and the day's status line.
func _today(v: VBoxContainer) -> void:
	var date := Daily.today()
	var index: int = Daily.index_for(date, P.count())
	var goal := P.goal(P.get_puzzle(index))
	var done: bool = Daily.is_solved(date)
	var b := _button(v, "Today · %s" % goal, func() -> void: host.open_puzzle(index), true)
	b.custom_minimum_size = Vector2(0, 56)
	b.accessibility_name = "Today's puzzle, %s, %s" % [goal, "solved" if done else "not solved"]
	if done:
		var t: Control = KeyIcon.new().setup("tick")
		t.scale = Vector2(0.8, 0.8)
		b.add_child(t)
		var place := func() -> void:
			t.position = Vector2(b.size.x - 12.0 - 38.4, (b.size.y - 38.4) * 0.5)
		b.resized.connect(place)
		place.call()
	_text(v, Daily.status_text(date), 16, SOFT_INK)


## A small gold medal: gold disc, ink ring and ink tick, so the state never rests on colour alone.
func _medal() -> Control:
	var m := Control.new()
	m.custom_minimum_size = Vector2(30, 30)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.draw.connect(func() -> void:
		var c := Vector2(15, 15)
		m.draw_circle(c, 14.0, GOLD)
		m.draw_arc(c, 13.0, 0.0, TAU, 32, INK, 2.0, true)
		m.draw_polyline(PackedVector2Array([Vector2(9, 15.5), Vector2(13.5, 20), Vector2(21, 10.5)]), INK, 3.0, true))
	return m


func _chip(i: int) -> Button:
	var b := Button.new()
	b.text = str(i + 1)
	var p := P.get_puzzle(i)
	var solved: bool = host.is_solved(i)
	var current: bool = i == host.index
	b.accessibility_name = "Puzzle %d, %s%s%s" % [i + 1, P.goal(p).to_lower(), ", solved" if solved else "", ", current" if current else ""]
	b.custom_minimum_size = Vector2(52, 52)
	var edge := EMBER_EDGE if current else Color("#9C9078")
	var w := 4 if current else 1
	var normal := Look.box(SECOND, 12, edge, w, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4))
	Look.dress(b, {"normal": normal, "hover": Look.box(SECOND.lightened(0.08), 12, INK, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4)),
		"pressed": Look.box(EMBER, 12, EMBER_EDGE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4)),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_num, 18)
	if solved:
		var t := KeyIcon.new().setup("tick")
		t.scale = Vector2(0.45, 0.45)
		t.position = Vector2(29, 1)
		b.add_child(t)
	b.pressed.connect(func() -> void:
		close_sheets()
		host.open_puzzle(i))
	return b
