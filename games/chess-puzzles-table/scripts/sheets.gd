extends RefCounted
## Chess Puzzles Table sheets: the "?" help sheet (the rules in three drawn steps, a key to
## every mark on the board, and "Why?" for the last hint), the menu with the language page, and
## the puzzle list. Every shown string goes through I18n.t, whole, never built from pieces.

const P = preload("res://scripts/puzzles.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const KeyIcon = preload("res://scripts/key_icon.gd")
const Daily = preload("res://scripts/daily.gd")
const I18n = preload("res://scripts/i18n.gd")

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
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/chess-puzzles-table/"

var host = null
var help_root: Control = null
var help_return: Control = null
## Which sheet is open: "help", "menu", "language", "list", or "" for none.
var page := ""
var scroll_box: ScrollContainer = null
## Opens the menu's web links. Tests replace it to capture the address.
var open_url: Callable = OS.shell_open


func _init(h) -> void:
	host = h


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_root = null
	scroll_box = null
	page = ""


func is_open() -> bool:
	return host.sheet_layer.get_child_count() > 0


## Android Back: the language page returns to the menu; any other sheet closes.
func back() -> void:
	if page == "language":
		open_menu(true)
	elif page == "":
		return
	else:
		_close_and_return()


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
	var inset := MarginContainer.new()  # keeps buttons clear of the scroll bar
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_left" if I18n.direction() == Control.LAYOUT_DIRECTION_RTL else "margin_right", 12)
	sc.add_child(inset)
	inset.add_child(v)
	scroll_box = sc
	if not host.motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long language takes a second line
	b.custom_minimum_size = Vector2(0, host.touch_min())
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
	var back_to := help_return
	help_return = null
	close_sheets()
	if back_to != null and is_instance_valid(back_to) and back_to.is_inside_tree():
		back_to.grab_focus()


func _heading(v: Control, text: String, size: int = 22) -> Label:
	return Look.label(v, I18n.t(text), host.f_title, size, INK)


func _text(v: Control, text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Look.label(v, text, host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Focuses a sheet control on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()


## Scrolls the list so that `row` is at the top of the visible part, once the list has its
## final sizes (wrapped lines settle a frame after the sheet opens).
func _reveal_later(sc: ScrollContainer, row: Control) -> void:
	for i in 2:
		await host.get_tree().process_frame
		if not is_instance_valid(sc) or not is_instance_valid(row) or not row.is_inside_tree():
			return
		sc.scroll_vertical = int(row.get_global_rect().position.y - sc.get_global_rect().position.y + sc.scroll_vertical)


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	page = "help"
	help_root = v
	v.name = "HelpSheet"
	_heading(v, "How to play", 28)
	_step(v, 1, I18n.t("Tap one of your pieces. Dots show where it can go."), "step_pick")
	_step(v, 2, I18n.t("Tap a dot to move. The other side answers on its own."), "step_move")
	_step(v, 3, I18n.t("Read the goal above the board: checkmate, win a piece, bring the pawn home, or hold a draw."), "step_goal")
	_heading(v, "Key")
	_key(v, "selected", I18n.t("Picked piece: the lit square"))
	_key(v, "dot", I18n.t("Dot: a square it can move to"))
	_key(v, "ring", I18n.t("Ring: a move that captures"))
	_key(v, "last", I18n.t("Gold squares: the last move"))
	_key(v, "check", I18n.t("Triangle: that king is in check"))
	_key(v, "hint", I18n.t("Lit frame: where the hint points"))
	_key(v, "climb", I18n.t("Pawn and arrow: bring the pawn to the last rank"))
	_key(v, "hold", I18n.t("Equals sign: hold on for a draw"))
	_key(v, "facing", I18n.t("Linked bars: the kings stand face to face, and whoever must move gives way"))
	_key(v, "pips", I18n.t("Diamonds: steps to go, ticked when done"))
	_key(v, "tick", I18n.t("Tick: a solved puzzle in the list"))
	_heading(v, "Why?")
	var why := Look.label(v, I18n.t(host.why_text) if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	close.accessibility_name = I18n.t("Close")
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
func open_menu(focus_language: bool = false) -> void:
	help_return = host.menu_btn
	var v := _sheet(0.6, 560.0)
	page = "menu"
	# The game's name is never translated.
	Look.label(v, "Chess Puzzles Table", host.f_title, 28, INK)
	Look.label(v, I18n.t("Solved %d of %d") % [host.solved_count(), P.count()], host.f_ui_bold, 18, INK)
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.board.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_localize_kit(v)
	var lang_btn := _button(v, I18n.t("Language: %s") % _language_name(), open_languages)
	lang_btn.name = "LanguageRow"
	if focus_language:
		_focus_later(lang_btn)
	_text(v, I18n.t("Every puzzle was made for this game and checked by a solver."), 16, SOFT_INK)
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16, SOFT_INK)
	_button(v, I18n.t("Privacy policy"), func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	_button(v, I18n.t("Support"), func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	_button(v, I18n.t("Close"), _close_and_return, true)


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long label takes a second line, never a wider sheet
	b.custom_minimum_size.y = host.touch_min()
	Look.dress_switch(b, SLATE, Color("#8E9AA5"), SHEET)
	b.toggled.connect(cb)
	return b


## The kit adds its own switches with English labels; these are its texts in our table. The
## statistics switch joins them a moment later, and only in store builds, so it is met as it
## enters the menu.
func _localize_kit(v: Node) -> void:
	for pattern in ["Feedback*Toggle", "Display*Toggle"]:
		for n in v.find_children(pattern, "BaseButton", true, false):
			_translate_switch(n)
			var home: Node = n.get_parent()
			if not home.child_entered_tree.is_connected(_on_switch_added):
				home.child_entered_tree.connect(_on_switch_added)


func _on_switch_added(n: Node) -> void:
	if n is BaseButton and n.name == &"TelemetryShareToggle":
		_translate_switch(n)


func _translate_switch(n: Node) -> void:
	var b := n as BaseButton
	b.set("text", I18n.t(str(b.get("text"))))
	b.accessibility_name = I18n.t(b.accessibility_name)
	b.accessibility_description = I18n.t(b.accessibility_description)


# ── language ────────────────────────────────────────────────────────────────
func _language_name() -> String:
	return I18n.t("Device language") if host.lang == "" else I18n.name_of(host.lang)


## Every shipped language, each written in its own script. Picking one redraws the game in it.
func open_languages() -> void:
	help_return = host.menu_btn
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title, host.f_num], true)
	var v := _sheet()
	page = "language"
	v.name = "LanguageSheet"
	_heading(v, "Language", 28)
	var chosen: Button = null
	for pair in [["", I18n.t("Device language")]] + I18n.offered():
		var code: String = pair[0]
		var on: bool = host.lang == code
		var b := _button(v, pair[1] + (" ✓" if on else ""), func() -> void:
			if host.lang != code:
				host.set_language(code)
			host.sheets.open_menu(true), on)
		b.name = "Lang_" + code
		b.accessibility_name = I18n.t("%s, chosen") % pair[1] if on else str(pair[1])
		if on:
			chosen = b
	_button(v, I18n.t("Back"), func() -> void: open_menu(true))
	if chosen != null:
		_focus_later(chosen)


# ── puzzle list ─────────────────────────────────────────────────────────────
func open_list() -> void:
	help_return = host.list_btn
	var v := _sheet(0.86, 700.0)
	page = "list"
	var sc := scroll_box
	v.name = "ListSheet"
	_heading(v, "Puzzles", 28)
	_today(v)
	var current_group: int = P.LIST[host.index]["group"]
	var reveal: Control = null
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
		var head_text := I18n.t(P.GROUPS[g]["name"])
		if complete:
			head_text += " · " + I18n.t("%d of %d solved") % [done, idxs.size()]
		var head := Look.label(head_row, head_text, host.f_ui_bold, 18, INK)
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var parts: Array[String] = [I18n.t(P.GROUPS[g]["name"]), I18n.t("%d of %d solved") % [done, idxs.size()]]
		if complete:
			parts.append(I18n.t("complete"))
		head.accessibility_name = ", ".join(parts)
		if complete:
			head_row.add_child(_medal())
		if g == current_group:
			reveal = head_row
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		v.add_child(flow)
		for i in idxs:
			flow.add_child(_chip(i))
		_text(v, I18n.t("%d of %d solved") % [done, idxs.size()], 16, SOFT_INK)
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	close.accessibility_name = I18n.t("Close")
	# The group that holds the current puzzle is in view when the list opens.
	if reveal != null and sc != null:
		_reveal_later(sc, reveal)


## The row above the groups: today's board by date, a tick when solved, and the day's status line.
func _today(v: VBoxContainer) -> void:
	var date := Daily.today()
	var index: int = Daily.index_for(date, P.count())
	var goal := I18n.t(P.goal(P.get_puzzle(index)))
	var done: bool = Daily.is_solved(date)
	var b := _button(v, I18n.t("Today · %s") % goal, func() -> void: host.open_puzzle(index), true)
	b.custom_minimum_size = Vector2(0, 56)
	b.accessibility_name = ", ".join([I18n.t("Today's puzzle"), goal, I18n.t("solved") if done else I18n.t("not solved")])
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
	# One whole phrase per part, joined with commas: nothing is built from translated sentences.
	var parts: Array[String] = [I18n.t("Puzzle %d") % (i + 1), I18n.t(P.goal(p))]
	if solved:
		parts.append(I18n.t("solved"))
	if current:
		parts.append(I18n.t("current"))
	b.accessibility_name = ", ".join(parts)
	b.custom_minimum_size = Vector2(host.touch_min(), host.touch_min())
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
