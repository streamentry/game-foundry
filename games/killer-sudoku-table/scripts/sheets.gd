extends RefCounted
## Killer Sudoku Table sheets: the "?" help sheet (rules in three drawn steps, a key to every
## mark, and "Why?" for the last hint), the menu, the language picker, the journey picker and
## the solved sheet.

const R = preload("res://scripts/rules.gd")
const J = preload("res://scripts/journey.gd")
const P = preload("res://scripts/palette.gd")
const M = preload("res://scripts/modes.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Icons = preload("res://scripts/icons.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")

var host = null
var help_root: Control = null
var solved_root: Control = null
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


## The solved screen itself is up, not another sheet opened after it.
func solved_showing() -> bool:
	return is_instance_valid(solved_root) and solved_root.is_inside_tree()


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
		# Long translations wrap onto a second line instead of widening the sheet.
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	_heading(v, I18n.t("How to play"), 28)
	_step(v, 1, I18n.t("Fill the grid so each row, column and 3 by 3 box holds 1 to 9 once."), _art("step_box", Vector2(110, 96)))
	match host.mode:
		"dots":
			_step(v, 2, I18n.t("A white dot joins two numbers that are one apart. A black dot joins a number and its double."), _art("step_dots", Vector2(230, 64)))
			_text(v, I18n.t("No dot means neither is true. That is a clue too."))
			_text(v, I18n.t("1 and 2 can have either dot, because both rules are true."))
		"ops":
			_step(v, 2, I18n.t("Each dashed group makes its corner number with the sign beside it. No repeats inside a group."), _art("step_ops", Vector2(230, 64)))
			_text(v, I18n.t("Groups with − or ÷ have two squares, in either order."))
		_:
			_step(v, 2, I18n.t("Each dashed group adds up to the small number in its corner. No repeats inside a group."), _art("step_cage", Vector2(220, 88)))
	_step(v, 3, I18n.t("Tap a square, then a number. Notes lets you pencil in maybes."), _art("step_tap", Vector2(220, 70)))
	_heading(v, I18n.t("Key"))
	match host.mode:
		"dots":
			_key(v, _art("white_dot", Vector2(56, 56)), I18n.t("White dot: the two numbers are one apart"))
			_key(v, _art("black_dot", Vector2(56, 56)), I18n.t("Black dot: one number is double the other"))
			_key(v, _art("given", Vector2(56, 56)), I18n.t("Shaded square: a number you start with"))
		"ops":
			_key(v, _art("op_cage", Vector2(56, 56)), I18n.t("Dashed outline: a group, its number and its sign"))
		_:
			_key(v, _art("cage", Vector2(56, 56)), I18n.t("Dashed outline with a number: a group and its total"))
	_key(v, _art("selected", Vector2(56, 56)), I18n.t("Yellow square with a heavy frame: the one you are on"))
	_key(v, _art("peers", Vector2(56, 56)), I18n.t("Tinted row, column and box of that square"))
	_key(v, _art("same", Vector2(56, 56)), I18n.t("Ring: another square with the same number"))
	_key(v, _art("notes", Vector2(56, 56)), I18n.t("Small numbers: your pencil notes"))
	_key(v, _art("wrong", Vector2(56, 56)), I18n.t("Slash and red: a number that does not fit (Check as I go)"))
	_key(v, _art("hint", Vector2(56, 56)), I18n.t("Double frame with lit squares: where the hint points"))
	_key(v, _art("bulb", Vector2(56, 56)), I18n.t("Hint: lights the next square. Tap again to fill it"))
	if host.mode != "dots":
		_key(v, _art("cage", Vector2(56, 56)), I18n.t("Cage sums: the number sets that still fit the cage you are on"))
	_key(v, _art("pencil", Vector2(56, 56)), I18n.t("Notes: numbers go in as pencil notes while it is on"))
	_key(v, _art("undo", Vector2(56, 56)), I18n.t("Undo and Redo: step back and forward through your moves"))
	_key(v, _art("erase", Vector2(56, 56)), I18n.t("Erase: clears the number and notes in the square"))
	_heading(v, I18n.t("Why?"))
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t("No hint used yet."), host.f_ui, 18, P.INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	close.accessibility_name = I18n.t("Close")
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
## `refocus` == "language" puts focus on the language row (after the picker closes).
func open_menu(refocus: String = "") -> void:
	help_return = host.menu_btn
	var v := _sheet()
	_heading(v, I18n.t("Killer Sudoku Table"), 28)
	Look.label(v, I18n.t("Solved %d of %d boards") % [_all_solved(), M.TOTAL], host.f_ui_bold, 18, P.INK)
	_button(v, I18n.t("Boards"), func() -> void: open_boards())
	v.add_child(_switch("CheckAsYouGoToggle", I18n.t("Check as I go"), host.check_go, func(on: bool) -> void:
		host.check_go = on
		host.persist()
		host.render()))
	if host.mode != "dots":
		v.add_child(_switch("CageSumsToggle", I18n.t("Cage sums"), host.cage_help, func(on: bool) -> void:
			host.cage_help = on
			host.persist()
			host.render()))
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_spoken_names(v)
	_heading(v, I18n.t("Language"), 20)
	var lang_btn := _button(v, _language_label(), open_languages)
	lang_btn.name = "LanguageButton"
	lang_btn.accessibility_name = I18n.t("Language: %s") % _language_label()
	_button(v, I18n.t("Start this board again"), func() -> void: host.restart_board())
	_text(v, I18n.t("A wrong number is slashed at once when Check as I go is on."), 16, P.INK_SOFT)
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16, P.INK_SOFT)
	_button(v, I18n.t("Close"), _close_and_return, true)
	if refocus == "language":
		_focus_later(lang_btn)


## The kit's switches translate their own text; their spoken names and explanations come from here.
func _spoken_names(v: Control) -> void:
	for n in ["FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle"]:
		var tb := v.find_child(n, true, false) as BaseButton
		if tb != null:
			tb.accessibility_name = I18n.t(tb.text)
			tb.accessibility_description = I18n.t(tb.accessibility_description)


func _journey_solved(m: String) -> int:
	var n := 0
	for k in host.solved_in(m):
		if int(k) <= M.COUNT:
			n += 1
	return n


func _all_solved() -> int:
	var n := 0
	for m in M.IDS:
		n += _journey_solved(m)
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
	# Long labels wrap instead of pushing the sheet off screen; the kit's switches wrap too.
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress_switch(b, P.VIOLET, Color("#8F8C84"), P.CELL)
	b.toggled.connect(cb)
	return b


# ── language ────────────────────────────────────────────────────────────────
func _language_label() -> String:
	if host.lang == "":
		return I18n.t("Device language") + " · " + I18n.name_of(TranslationServer.get_locale())
	return I18n.name_of(host.lang)


## Every language the game ships, each written in its own script, plus "Device language".
## Picking one rebuilds the screen in that language and reopens the menu.
func open_languages() -> void:
	help_return = host.menu_btn
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title, host.f_num], true)
	var v := _sheet(true, 0.8, 760.0)
	v.name = "LanguageSheet"
	_heading(v, I18n.t("Language"), 28)
	var device := _choice(v, I18n.t("Device language"), host.lang == "", "")
	device.name = "LangDevice"
	var chosen: Button = device
	for p in I18n.offered():
		var b := _choice(v, p[1], host.lang == p[0], p[0])
		b.name = "Lang_" + p[0]
		if host.lang == p[0]:
			chosen = b
	_button(v, I18n.t("Close"), func() -> void:
		open_menu("language"), true)
	_focus_later(chosen)


func _choice(v: Control, text: String, on: bool, code: String) -> Button:
	var b := Button.new()
	b.text = text + (" ✓" if on else "")
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.accessibility_name = (I18n.t("%s, selected") if on else "%s") % text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var fill := P.HILITE_SOFT if on else P.PAPER_DEEP
	Look.dress(b, {"normal": Look.key(fill, 12, P.VIOLET_DEEP if on else P.INK_SOFT, 3),
		"hover": Look.key(fill.lightened(0.08), 12, P.INK, 3), "pressed": Look.box(P.VIOLET, 12, P.VIOLET_DEEP, 1),
		"focus": Look.focus_ring(P.INK, 12), "ink": P.INK}, host.f_ui_bold, 18)
	b.add_theme_color_override("font_pressed_color", P.ON_VIOLET)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		if on:
			open_menu("language")
		else:
			close_sheets()
			host.set_language(code))
	v.add_child(b)
	return b


# ── journey picker ──────────────────────────────────────────────────────────
func open_boards(m: String = "") -> void:
	if m == "":
		m = host.mode
	help_return = host.menu_btn
	var v := _sheet(true, 0.86, 720.0)
	_heading(v, I18n.t("Journey"), 28)
	var tabs := {}
	v.add_child(host.mode_tabs(func(other: String) -> void: open_boards(other), tabs))
	host.dress_tab(tabs[m], true)
	if m == "cages":
		_today_button(v)
	# Straight back to where the player stopped in this mode.
	_button(v, M.label(m, host.board_in(m)), func() -> void: host.open_mode(m), m != "cages")
	Look.label(v, I18n.t("Solved %d of %d") % [_journey_solved(m), M.COUNT], host.f_ui_bold, 18, P.INK_SOFT)
	var badges := Milestones.badges_text(M.TOTAL)
	if badges != "":
		_text(v, badges, 18, P.INK_SOFT)
	var goal := Milestones.next_text(M.TOTAL)
	if goal != "":
		_text(v, goal, 18, P.INK_SOFT)
	var ends: Array = [12, 24, 36, J.COUNT] if m == "cages" else M.TIER_ENDS
	var from := 1
	for t in ends.size():
		_heading(v, I18n.t(R.DIFFS[t]) if t < 3 else I18n.t("More boards"), 20)
		_board_grid(v, range(from, ends[t] + 1), m)
		from = ends[t] + 1
	_button(v, I18n.t("Close"), _close_and_return, true)
	_focus_later(tabs[m])


## The one primary entry to today's board, with a tick once it is solved and a calm status line.
func _today_button(v: VBoxContainer) -> void:
	var today := Daily.today()
	var done := Daily.is_solved(today)
	var b: Button = host.primary_button(I18n.t("Today's board"), I18n.t("Today's board"))
	b.accessibility_description = I18n.t("Plays the same board as everyone today. Does not change your journey.")
	if done:
		b.draw.connect(func() -> void:
			Icons.draw(b, "done", Rect2(Vector2(b.size.x - 30, 8), Vector2(18, 18)), null, P.ON_VIOLET, P.ON_VIOLET))
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		host.open_daily())
	v.add_child(b)
	_text(v, Daily.status_text(today), 18, P.INK_SOFT)


func _board_grid(v: VBoxContainer, numbers: Array, m: String) -> void:
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for num in numbers:
		var n: int = num
		var b := BoardBtn.new()
		b.text = str(n)
		var solved_board: bool = host.solved_in(m).has(n)
		var name_fmt := I18n.t("Board %d, %s, solved") if solved_board else I18n.t("Board %d, %s")
		b.accessibility_name = name_fmt % [n, M.diff_name(m, n)]
		b.custom_minimum_size = Vector2(44, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.done = solved_board
		b.current = m == host.mode and n == host.board_no and not host.daily_mode
		Look.dress(b, {"normal": Look.key(P.CELL if not b.done else P.VIOLET_TINT, 10, P.INK_SOFT, 3),
			"hover": Look.key(P.HILITE_SOFT, 10, P.INK, 3), "pressed": Look.box(P.VIOLET, 10, P.VIOLET_DEEP, 1),
			"focus": Look.focus_ring(P.INK, 10), "ink": P.INK}, host.f_num, 20)
		b.add_theme_color_override("font_pressed_color", P.ON_VIOLET)
		b.pressed.connect(func() -> void:
			host.motion.press(b)
			# The board already on screen just comes back, with its undo.
			if b.current:
				close_sheets()
			else:
				host.goto_board(n, m))
		grid.add_child(b)


# ── solved ──────────────────────────────────────────────────────────────────
func show_solved() -> void:
	if not host.is_done():
		return
	var daily: bool = host.daily_mode
	var v := _sheet(true, 0.8, 520.0)
	solved_root = v
	var seal := _art("seal", Vector2(96, 96))
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(seal)
	var heading := I18n.t("Today's board solved") if daily else I18n.t("Board %d solved") % host.board_no
	var title := Look.label(v, heading, host.f_title, 28, P.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	var sub_text := (I18n.t("Today · %s") % I18n.t(R.DIFFS[1])) if daily \
		else I18n.t("%s · %d of %d solved") % [M.diff_name(host.mode, host.board_no), _journey_solved(host.mode), M.COUNT]
	var sub := Look.label(v, sub_text, host.f_ui_bold, 18, P.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, true)
	sub.accessibility_name = sub.text
	if host.solve_note != "":
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(row)
		row.add_child(_art("badge", Vector2(40, 40)))
		var note := _text(row, host.solve_note, 18, P.INK)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.accessibility_name = host.solve_note
	var nx := _button(v, I18n.t("Back to the journey") if daily else I18n.t("Next board"), func() -> void: host.next_board(), true)
	nx.accessibility_name = nx.text
	_focus_later(nx)
	_button(v, I18n.t("Boards"), func() -> void: open_boards())
	_button(v, I18n.t("View the board"), close_sheets)
	if not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.get_global_rect().get_center(), [P.VIOLET, P.HILITE, P.INK, P.CELL])
	Feedback.play("solve", host)
