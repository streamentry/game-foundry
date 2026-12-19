extends RefCounted
## Mine Sweep Table sheets: the "?" help sheet (rules in three illustrated steps, a key to every
## mark, and "Why?" for the last hint), the menu, and the end-of-board sheet.

const R = preload("res://scripts/rules.gd")
const Pal = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Cell = preload("res://scripts/cell.gd")
const IconView = preload("res://scripts/icon_view.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")

const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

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


func _sheet(frac: float = 0.74, cap: float = 680.0) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.09, 0.12, 0.17, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(Pal.PAPER_LIGHT, 20, Pal.LINE, 1, Pal.SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 8
	panel.offset_right = -8
	panel.offset_bottom = -8
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var limit := minf(host.get_viewport_rect().size.y * frac, cap)
	sc.custom_minimum_size = Vector2(0, minf(limit, 120.0))
	panel.add_child(sc)
	sc.add_child(v)
	_fit_later(sc, v, limit, 3)
	if not host.motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


## A sheet is as tall as its content, up to `limit`; the content's height is known a few frames after layout.
func _fit_later(sc: ScrollContainer, v: Control, limit: float, frames: int) -> void:
	if frames <= 0 or not host.is_inside_tree():
		return
	(func() -> void:
		if not is_instance_valid(sc) or not is_instance_valid(v) or not sc.is_inside_tree():
			return
		sc.custom_minimum_size.y = minf(v.get_combined_minimum_size().y + 2.0, limit)
		_fit_later(sc, v, limit, frames - 1)).call_deferred()


func _button(parent: Node, text: String, cb: Callable, primary: bool = false, a11y: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y if a11y != "" else text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Long translated labels wrap instead of widening the sheet past the screen.
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fill := Pal.PERSIMMON_DEEP if primary else Pal.PAPER
	var ink := Pal.PAPER_LIGHT if primary else Pal.INK
	var edge := Pal.INK if primary else Pal.TILE_EDGE
	Look.dress(b, {"normal": Look.key(fill, 12, edge, 3), "hover": Look.key(fill.lightened(0.06), 12, Pal.INK, 3),
		"pressed": Look.box(fill.darkened(0.12), 12, edge, 1), "focus": Look.focus_ring(Pal.INK, 12), "ink": ink,
		"ink_disabled": Pal.SOFT_INK}, host.f_ui_bold, 18)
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
	return Look.label(v, text, host.f_title, size, Pal.INK)


func _text(v: Control, text: String, size: int = 18, color: Color = Pal.INK) -> Label:
	var l := Look.label(v, text, host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _row(sep: int = 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	return row


func _mini(kind: String, n: int = 0, px: float = 38.0) -> Control:
	var c := Cell.new()
	c.setup(host.f_num)
	c.make_static(kind, n, px)
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return c


func _icon(kind: String, px: float = 30.0) -> IconView:
	var v := IconView.new()
	v.kind = kind
	v.custom_minimum_size = Vector2(px, px)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return v


func _arrow() -> Label:
	var l := Look.label(null, "→", host.f_title, 26, Pal.SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.custom_minimum_size = Vector2(26, 0)
	l.accessibility_name = I18n.t("then")
	return l


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	help_root = v
	v.name = "HelpSheet"
	_heading(v, I18n.t("How to play"), 28)
	_step(v, 1, I18n.t("Tap a square to dig. Your first tap is always safe."), _art_dig())
	_step(v, 2, I18n.t("A number counts the mines touching that square, all eight around it."), _art_count())
	_step(v, 3, I18n.t("Hold a square to flag a mine. Tap a number with all its flags to open the rest."), _art_chord())
	_heading(v, I18n.t("Key"))
	_key(v, _mini("hidden"), I18n.t("Hidden square: tap to dig, hold to flag"))
	_key(v, _mini("flag"), I18n.t("Flag: marks a mine you found"))
	_key(v, _mini("num", 3), I18n.t("Number: mines next to it, repeated as dots"))
	_key(v, _icon("burr"), I18n.t("Mine counter: mines minus your flags"))
	var modes := _row(6)
	modes.add_child(_icon("trowel", 26))
	modes.add_child(_icon("pennant", 26))
	_key(v, modes, I18n.t("Reveal and Flag: choose what a tap does; a hold does the other"))
	_key(v, _icon("bulb"), I18n.t("Hint button: opens one square that is certainly safe"))
	_key(v, _icon("undo"), I18n.t("Undo button: takes back your last move"))
	var lit := _mini("num", 1)
	lit.lit = true
	_key(v, lit, I18n.t("Lit square: the one the hint opened"))
	var clue := _mini("num", 2)
	clue.clue = true
	_key(v, clue, I18n.t("Outlined number: the clue behind the hint"))
	_key(v, _mini("mine"), I18n.t("Mine: shown when a board ends"))
	_key(v, _mini("wrong"), I18n.t("Crossed flag: a flag on a square with no mine"))
	_heading(v, I18n.t("Why?"))
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t("No hint used yet."), host.f_ui, 18, Pal.INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	_focus_later(close)


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, Pal.PERSIMMON_DEEP)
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


func _art_dig() -> Control:
	var row := _row(4)
	row.add_child(_mini("hidden"))
	row.add_child(_arrow())
	row.add_child(_mini("num", 1))
	row.add_child(_mini("open"))
	row.add_child(_mini("num", 1))
	return row


func _art_count() -> Control:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	for spec in [["hidden", 0], ["mine", 0], ["hidden", 0], ["hidden", 0], ["num", 2], ["mine", 0], ["hidden", 0], ["hidden", 0], ["hidden", 0]]:
		grid.add_child(_mini(spec[0], spec[1]))
	grid.accessibility_name = I18n.t("A two with two mines touching it")
	return grid


func _art_chord() -> Control:
	var row := _row(2)
	row.add_child(_mini("flag", 0, 36))
	row.add_child(_mini("num", 1, 36))
	row.add_child(_mini("hidden", 0, 36))
	row.add_child(_arrow())
	row.add_child(_mini("flag", 0, 36))
	row.add_child(_mini("num", 1, 36))
	row.add_child(_mini("num", 2, 36))
	return row


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := _row(12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(60, 48)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(refocus: String = "") -> void:
	help_return = host.menu_btn
	var v := _sheet()
	_heading(v, I18n.t("Minesweeper Table"), 28)
	_journey(v)
	_heading(v, I18n.t("Board size"))
	for lv in R.LEVELS.size():
		var spec: Dictionary = R.LEVELS[lv]
		var level_name := I18n.t(spec["name"])
		var text := I18n.t("%s · %d × %d · %d mines") % [level_name, spec["w"], spec["h"], spec["mines"]]
		var b := _button(v, text, func() -> void:
			close_sheets()
			host.start_board(lv, false, lv == host.level and not host.daily),
			host.level == lv, I18n.t("%s board, %d by %d, %d mines") % [level_name, spec["w"], spec["h"], spec["mines"]])
		b.add_to_group("level_button")
	var today := Time.get_date_dict_from_system()
	_button(v, I18n.t("Daily board · %s %d") % [I18n.t(MONTHS[int(today["month"]) - 1]), int(today["day"])], func() -> void:
		close_sheets()
		host.start_board(host.level, true, false))
	_button(v, I18n.t("New board"), func() -> void:
		close_sheets()
		host.start_board(host.level, false, true))
	_button(v, I18n.t("Retry this board"), func() -> void:
		close_sheets()
		host.retry())
	_heading(v, I18n.t("Settings"))
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_spoken_names(v)
	v.add_child(_switch("TimerToggle", I18n.t("Show timer"), host.timer_on, func(on: bool) -> void:
		host.timer_on = on
		host.persist()
		host.render()))
	_heading(v, I18n.t("Language"), 20)
	var lang_btn := _button(v, _language_label(), open_languages)
	lang_btn.name = "LanguageButton"
	lang_btn.accessibility_name = I18n.t("Language: %s") % _language_label()
	_button(v, I18n.t("Replay tips"), func() -> void:
		close_sheets()
		host.replay_tips())
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16, Pal.SOFT_INK)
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


## Journey: boards cleared, badges so far, the next goal and the forgiving daily streak. Calm, no countdown.
## The next goal stops at the last named badge (200), since the game has no fixed board count.
func _journey(v: VBoxContainer) -> void:
	_heading(v, I18n.t("Journey"))
	var solved_boards: int = host.cleared_total()
	var cleared_line := I18n.t("1 board cleared") if solved_boards == 1 else I18n.t("%d boards cleared") % solved_boards
	Look.label(v, cleared_line, host.f_ui_bold, 18, Pal.INK).accessibility_name = cleared_line
	var badges := Milestones.badges_text(R.JOURNEY_TOTAL)
	if badges != "":
		_text(v, badges, 18, Pal.INK)
	var goal := Milestones.next_text(Milestones.STEPS.back())
	if goal != "":
		_text(v, goal, 18, Pal.SOFT_INK)
	var streak := Daily.status_text(Daily.today())
	if streak != "":
		_text(v, streak, 18, Pal.SOFT_INK)


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", Pal.INK)
	b.custom_minimum_size.y = 48
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress_switch(b, Pal.INK, Color("#8A7F66"), Pal.PAPER_LIGHT)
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
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title], true)
	var v := _sheet(0.8, 760.0)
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
		# Back to the current language's own fallbacks: the full list is taller (see i18n.gd).
		I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title])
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
	var fill := Pal.PAPER_LIGHT if on else Pal.PAPER
	Look.dress(b, {"normal": Look.key(fill, 12, Pal.INK if on else Pal.TILE_EDGE, 3),
		"hover": Look.key(fill.lightened(0.06), 12, Pal.INK, 3), "pressed": Look.box(Pal.TILE_LIP, 12, Pal.INK, 1),
		"focus": Look.focus_ring(Pal.PERSIMMON_DEEP, 12), "ink": Pal.INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		if on:
			I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title])
			open_menu("language")
		else:
			close_sheets()
			host.set_language(code))
	v.add_child(b)
	return b


# ── end of board ────────────────────────────────────────────────────────────
func show_end() -> void:
	if not R.over(host.st):
		return
	var won: bool = host.st["phase"] == "won"
	var v := _sheet(0.86, 560.0)
	var title := Look.label(v, I18n.t("Board cleared") if won else I18n.t("You dug a mine"), host.f_title, 28, Pal.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	var stamp := _icon("stamp" if won else "burr", 56)
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stamp.accessibility_name = I18n.t("Cleared") if won else I18n.t("Mine")
	v.add_child(stamp)
	var line: String = host.board_label() if won else "%s · %s" % [host.board_label(), _opened_line()]
	var info := Look.label(v, line, host.f_ui_bold, 18, Pal.INK, HORIZONTAL_ALIGNMENT_CENTER)
	info.accessibility_name = line
	if won and host.milestone_line != "":
		_text(v, host.milestone_line, 18, Pal.INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not won and host.why_text != "":
		_text(v, host.why_text, 18, Pal.INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if host.timer_on:
		_text(v, I18n.t("Time %s") % host.time_text(), 18, Pal.SOFT_INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if host.hints_used > 0:
		_text(v, I18n.t("Hints used: %d") % host.hints_used, 16, Pal.SOFT_INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var first: Button = null
	if won:
		first = _button(v, I18n.t("Next board"), func() -> void:
			close_sheets()
			host.start_board(host.level, false, true), true)
	else:
		var can_undo: bool = host.can_undo()
		if can_undo:
			first = _button(v, I18n.t("Undo that move"), func() -> void:
				close_sheets()
				host.undo(), true)
		var retry := _button(v, I18n.t("Retry this board"), func() -> void:
			close_sheets()
			host.retry(), not can_undo)
		if first == null:
			first = retry
		_button(v, I18n.t("New board"), func() -> void:
			close_sheets()
			host.start_board(host.level, false, true))
	_button(v, I18n.t("Look at the board"), func() -> void:
		close_sheets()
		host.render())
	_focus_later(first)


func _opened_line() -> String:
	return I18n.t("%d of %d safe squares open") % [R.opened(host.st), R.safe_total(host.st)]


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
