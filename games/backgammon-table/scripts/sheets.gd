extends RefCounted
## Backgammon Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, and "Why?" for the last hint), the menu and the end-of-game sheet.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const P = preload("res://scripts/pieces.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const DieFace = preload("res://scripts/kit/die_face.gd")

const PARCHMENT := Color("#F6EEDD")
const INK := Color("#2A1A12")
const SOFT_INK := Color("#5A4234")
const LEATHER := Color("#7A3F22")
const GOLD := Color("#E3B04B")
const GOLD_EDGE := Color("#7C5A14")
const LINE := Color("#E0D0B6")
const SHADOW := Color(0, 0, 0, 0.4)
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


func _sheet(scrollable: bool = true, frac: float = 0.74, cap: float = 680.0) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.05, 0.02, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(PARCHMENT, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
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
	var fill := GOLD if primary else Color("#EADCC4")
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if primary else Color("#A58A6C"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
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


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	help_root = v
	v.name = "HelpSheet"
	_heading(v, "How to play", 28)
	_step(v, 1, "Roll two dice. Each die moves one checker that many points. Run up the left side, cross the top, come home bottom right.", _illus_dice())
	_step(v, 2, "Land on an open point, one of yours, or a lone computer checker to hit it. Two or more computer checkers block the way.", _illus_hit())
	_step(v, 3, "Bring all 15 checkers home, then bear them off. The first to bear off all 15 wins.", _illus_tray())
	_heading(v, "Key")
	_key(v, _icon("you"), "Your checker: solid")
	_key(v, _icon("cpu"), "Computer checker: ringed")
	_key(v, _icon("many"), "Number badge: more checkers than fit")
	_key(v, _icon("lifted"), "Picked-up checker: gold ring")
	_key(v, _icon("target"), "Gold diamond: where it can land")
	_key(v, _icon("star"), "Gold star: the hint")
	_key(v, _icon("trail"), "Ring and diamond: where the computer moved")
	_key(v, _icon("bar"), "Bar: hit checkers wait here to re-enter")
	_key(v, _icon("tray"), "Tray: borne-off checkers")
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
	var num := Look.label(row, str(n), host.f_num, 30, LEATHER)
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
		col.add_child(art)


func _row(sep: int = 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	return row


func _arrow() -> Label:
	var l := Look.label(null, "→", host.f_title, 28, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.custom_minimum_size = Vector2(30, 0)
	l.accessibility_name = "then"
	return l


func _icon(kind: String) -> Control:
	var i := P.Icon.new()
	i.setup(kind, host.look)
	return i


func _mini_die(v: int, mine: bool = true) -> DieFace:
	var d := DieFace.new()
	d.setup(v, host.look_you if mine else host.look_cpu)
	d.custom_minimum_size = Vector2(44, 44)
	d.focus_mode = Control.FOCUS_NONE
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return d


func _illus_dice() -> Control:
	var row := _row(8)
	row.add_child(_mini_die(5))
	row.add_child(_mini_die(2))
	row.add_child(_arrow())
	var m := P.Mini.new()
	m.setup({"side": 0, "n": 2, "color": host.TEAL, "mark": "target"}, host.look)
	row.add_child(m)
	return row


func _illus_hit() -> Control:
	var row := _row(8)
	var a := P.Mini.new()
	a.setup({"side": 1, "n": 1, "color": host.RUST, "mark": "target"}, host.look)
	row.add_child(a)
	var b := P.Mini.new()
	b.setup({"side": 1, "n": 2, "color": host.TEAL, "mark": "block"}, host.look)
	row.add_child(b)
	return row


func _illus_tray() -> Control:
	var t := P.Tray.new()
	t.setup(15, host.look)
	return t


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := _row(12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(76, 56)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	help_return = host.menu_btn
	var v := _sheet()
	_heading(v, "Backgammon Table", 28)
	if host.games_played > 0:
		Look.label(v, "Games won %d of %d" % [host.games_won, host.games_played], host.f_ui_bold, 18, INK)
		_pip_line(v)
	_heading(v, "Computer level", 20)
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 8)
	v.add_child(seg)
	var group := ButtonGroup.new()
	for i in AI.LEVELS.size():
		seg.add_child(_level_button(str(AI.LEVELS[i]), i, group))
	if host.games_played == 0:
		_pip_line(v)
	v.add_child(_switch("AutoMoveToggle", "Move for me when only one move", host.auto_move, func(on: bool) -> void:
		host.auto_move = on
		host.persist()))
	v.add_child(_switch("GammonToggle", "Gammon counts double", host.gammon_double, func(on: bool) -> void:
		host.gammon_double = on
		host.persist()))
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_button(v, "New game", func() -> void:
		close_sheets()
		host.new_game())
	_text(v, "One game wins. No doubling cube. With the gammon option on, a gammon or backgammon scores 2.", 16, SOFT_INK)
	_text(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", 16, SOFT_INK)
	_button(v, "Close", _close_and_return, true)


func _pip_line(v: VBoxContainer) -> void:
	var p: Array = R.pip_summary(host.st)
	var text := "Pips to go: you %d, computer %d" % [p[0], p[1]]
	var l := Look.label(v, text, host.f_ui, 18, INK)
	l.accessibility_name = text


func _level_button(text: String, i: int, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.name = "Level" + text
	b.text = text
	b.accessibility_name = text
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = host.level == i
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(b, {"normal": Look.box(Color("#EADCC4"), 12, Color("#A58A6C"), 2),
		"hover": Look.box(Color("#F2E6D0"), 12, INK, 2), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 3),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.level = i
		host.persist())
	return b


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
	Look.dress_switch(b, LEATHER, Color("#A89480"), PARCHMENT)
	b.toggled.connect(cb)
	return b


# ── end of game ─────────────────────────────────────────────────────────────
func show_game_end() -> void:
	if host.st["phase"] != "over":
		return
	var res: Dictionary = host.st["result"]
	var winner: int = int(res["winner"])
	var kind: String = str(res["kind"])
	var v := _sheet(true, 0.9, 560.0)
	var head := "You win" if winner == 0 else "Computer wins"
	if kind != "single":
		head += " a " + kind
	var title := Look.label(v, head, host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = head
	var off: Array = res["off"]
	var line := Look.label(v, "Borne off: you %d, computer %d" % [off[0], off[1]], host.f_ui_bold, 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	line.accessibility_name = line.text
	var p: Array = R.pip_summary(host.st)
	var pips_left := Look.label(v, "Pips left: you %d, computer %d" % [p[0], p[1]], host.f_ui, 18, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	pips_left.accessibility_name = pips_left.text
	var tally := Look.label(v, "Score: you %d, computer %d" % [host.scores[0], host.scores[1]], host.f_ui, 18, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	tally.accessibility_name = tally.text
	var art := CenterContainer.new()
	art.add_child(_illus_tray() if winner == 0 else _icon("cpu"))
	v.add_child(art)
	var nx := _button(v, "New game", func() -> void:
		close_sheets()
		host.new_game(), true)
	_focus_later(nx)
	_button(v, "View the board", close_sheets)
	if winner == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [host.TEAL, host.RUST, host.GOLD, host.BONE])
	Feedback.play("solve" if winner == 0 else "chime", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
