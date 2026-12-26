extends RefCounted
## TriPeaks Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, and "Why?" for the last hint), the menu and the deal-cleared sheet.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Deals = preload("res://scripts/deals.gd")
const WeekRow = preload("res://scripts/week_row.gd")
const I18n = preload("res://scripts/i18n.gd")

const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const SOFT_INK := Color("#3B5247")
const FOREST := Color("#1B5240")
const AMBER := Color("#F2B544")
const AMBER_EDGE := Color("#8A5E10")
const LINE := Color("#C9DDD0")
const SHADOW := Color(0, 0, 0, 0.4)
const SLOT := Color("#1B5240")
const SLOT_EDGE := Color("#8CC4A8")
const BACK := Color("#5B2A3F")
const BACK_INK := Color("#F0DDBB")
const NO_HINT := "No hint used yet."
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/tripeaks-table/"

var host = null
var help_root: Control = null
var help_return: Control = null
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


func _sheet(scrollable: bool = true) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(IVORY, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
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
		sc.custom_minimum_size = Vector2(0, minf(host.get_viewport_rect().size.y * 0.72, 660.0))
		panel.add_child(sc)
		var inset := MarginContainer.new()  # keeps buttons clear of the scroll bar
		inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inset.add_theme_constant_override("margin_left" if I18n.direction() == Control.LAYOUT_DIRECTION_RTL else "margin_right", 12)
		sc.add_child(inset)
		inset.add_child(v)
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
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long language takes a second line
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := AMBER if primary else Color("#E2EEE5")
	Look.dress(b, {"normal": Look.key(fill, 12, AMBER_EDGE if primary else Color("#7FA08C"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(AMBER, 12, AMBER_EDGE, 1),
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


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	help_root = v
	v.name = "HelpSheet"
	Look.label(v, I18n.t("How to play"), host.f_title, 28, INK)
	_step(v, 1, I18n.t("Clear all 28 cards from the three peaks."), _illus_peak())
	_step(v, 2, I18n.t("Tap an open card that is one higher or lower than the pile card. Ace and King are neighbours."), _illus_match())
	_step(v, 3, I18n.t("Nothing fits? Tap the stock to turn a new pile card."), _illus_stock())
	Look.label(v, I18n.t("Key"), host.f_title, 22, INK)
	_key(v, _mini(8, false, true), I18n.t("Face-down card: it turns over when both cards on top of it are gone"))
	_key(v, _mini(33), I18n.t("Open card: tap it if it is one higher or lower than the pile card"))
	_key(v, _pile_icon(), I18n.t("Pile card: the card you match"))
	_key(v, _stock_icon(), I18n.t("Stock: the number left. Tap to turn the next pile card"))
	_key(v, _mini(5, true), I18n.t("Lit outline: the hint's card"))
	_key(v, _back_icon(), I18n.t("Go back: returns to the last place where the deal can still be won"))
	_key(v, _pips_icon(), I18n.t("Run pips: cards cleared in a row since the last stock turn"))
	Look.label(v, I18n.t("Why?"), host.f_title, 22, INK)
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	_focus_later(close)


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, AMBER_EDGE)
	num.custom_minimum_size.x = 22
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var l := Look.label(col, text, host.f_ui, 18, INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if art != null:
		var room := MarginContainer.new()  # keeps the picture off the words
		room.add_theme_constant_override("margin_top", 8)
		room.add_child(art)
		col.add_child(room)


func _mini(c: int, lifted: bool = false, down: bool = false) -> CardFace:
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], host.look)
	f.custom_minimum_size = Vector2(40, 56)
	f.lifted = lifted
	f.face_down = down
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


## A tiny peak: one card behind two, as the game lays them out. A container, so it lands on the
## right side in right-to-left languages.
class TinyPeak extends Container:
	const CARD := Vector2(40, 56)
	const SPOTS := [Vector2(36, 0), Vector2(0, 26), Vector2(72, 26)]

	func _init() -> void:
		custom_minimum_size = Vector2(112, 84)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			for k in get_child_count():
				fit_child_in_rect(get_child(k), Rect2(SPOTS[k], CARD))


func _illus_peak() -> Control:
	var box := TinyPeak.new()
	for c in [33, 4, 20]:
		box.add_child(_mini(c, false, true))
	return box


func _illus_match() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for c in [5, 32, 46]:  # 6 of clubs, 7 of hearts (the pile card), 8 of spades
		row.add_child(_mini(c))
	return row


func _illus_stock() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_stock_icon())
	row.add_child(_mini(18))
	return row


func _pile_icon() -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(40, 56)
	p.add_theme_stylebox_override("panel", Look.box(SLOT, 6, SLOT_EDGE, 1))
	var inner := _mini(26 + 6)
	inner.custom_minimum_size = Vector2(36, 50)
	p.add_child(inner)
	return p


func _stock_icon() -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(40, 56)
	p.add_theme_stylebox_override("panel", Look.box(BACK, 6, BACK_INK, 1))
	var l := Look.label(p, "23", host.f_num, 18, BACK_INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return p


func _back_icon() -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(56, 40)
	p.add_theme_stylebox_override("panel", Look.key(AMBER, 12, AMBER_EDGE, 3))
	Look.label(p, "−6", host.f_num, 20, INK, HORIZONTAL_ALIGNMENT_CENTER).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p


func _pips_icon() -> Control:
	var strip: Control = host.Board.PipStrip.new()
	strip.count = 4
	strip.custom_minimum_size = Vector2(174, 24)
	strip.lit_color = AMBER_EDGE
	strip.edge_color = SOFT_INK
	return strip


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(64, 60)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := Look.label(row, text, host.f_ui, 18, INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(focus_language: bool = false) -> void:
	help_return = host.menu_btn
	var v := _sheet()
	Look.label(v, I18n.t("TriPeaks Table"), host.f_title, 28, INK)
	_daily_block(v)
	if host.games_played > 0:
		var stats := I18n.t("Deals %d · won %d") % [host.games_played, host.games_won]
		if host.best_moves > 0:
			stats = I18n.t("Deals %d · won %d · best %d moves") % [host.games_played, host.games_won, host.best_moves]
		_text(v, stats, host.f_ui_bold, 18, INK)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	# During a daily deal this brings the numbered deal back, so the button says Next deal.
	_button(row, I18n.t("New deal") if host.daily_day < 0 else I18n.t("Next deal"), func() -> void:
		close_sheets()
		host.next_deal())
	_button(row, I18n.t("Start over"), func() -> void:
		close_sheets()
		host.restart_deal())
	if host.has_previous():
		_button(v, I18n.t("Previous deal"), func() -> void:
			close_sheets()
			host.previous_deal()).name = "PreviousButton"
	if Deals.winnable(host.deal_no):  # a game saved by 1.0.0 can be on a deal that cannot
		_text(v, I18n.t("Every deal here can be won. Deals that cannot are left out."), host.f_ui, 16, SOFT_INK).name = "WinnableLine"
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	v.add_child(_switch("FourColourToggle", I18n.t("Four-colour suits"), host.four_colour, func(on: bool) -> void:
		host.four_colour = on
		host.look["four_color"] = on
		for f in host.faces.values():
			(f as CardFace).queue_redraw()
		host.persist()))
	Feedback.attach_toggles(host)
	_localize_kit(v)
	var lang_btn := _button(v, I18n.t("Language: %s") % _language_name(), open_languages)
	lang_btn.name = "LanguageRow"
	if focus_language:
		_focus_later(lang_btn)
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), host.f_ui, 16, SOFT_INK)
	_button(v, I18n.t("Privacy policy"), func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	_button(v, I18n.t("Support"), func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	_button(v, I18n.t("Close"), _close_and_return, true)


## Today's deal and the last seven days: a ticked disc for each daily deal cleared, an open
## ring for the rest. No streak is counted and a missed day costs nothing.
func _daily_block(v: VBoxContainer) -> void:
	var cleared: bool = host.daily_cleared_today()
	var b := _button(v, I18n.t("Today's deal · cleared") if cleared else I18n.t("Today's deal"), func() -> void:
		close_sheets()
		host.play_daily(), not cleared)
	b.name = "DailyButton"
	var row := WeekRow.new()
	row.name = "WeekRow"
	row.marks = Deals.week(host.daily_cleared, host.today())
	row.accessibility_name = I18n.t("This week: %d of 7 daily deals cleared") % row.marks.count(true)
	v.add_child(row)


func _text(v: Control, text: String, font: Font, size: int, ink: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Look.label(v, text, font, size, ink, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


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
	v.name = "LanguageSheet"
	Look.label(v, I18n.t("Language"), host.f_title, 28, INK)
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


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	# Every state: a switched-on label fell back to the theme's white and vanished on the sheet.
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, INK)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 48
	Look.dress_switch(b, FOREST, Color("#9DB8A8"), IVORY)
	b.toggled.connect(cb)
	return b


# ── deal cleared ────────────────────────────────────────────────────────────
func show_win() -> void:
	if not host.done:
		return
	var v := _sheet(false)
	var daily: bool = host.daily_day >= 0
	var title := _text(v, I18n.t("Daily deal cleared") if daily else I18n.t("Deal %d cleared") % host.deal_no, host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	Look.label(v, I18n.t("%d moves") % host.moves, host.f_num, 40, FOREST, HORIZONTAL_ALIGNMENT_CENTER)
	if host.games_played > 0:
		_text(v, I18n.t("Deals %d · won %d") % [host.games_played, host.games_won], host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var nx := _button(v, I18n.t("Next deal"), func() -> void:
		close_sheets()
		host.next_deal(), true)
	_focus_later(nx)
	if not host.daily_cleared_today():
		_button(v, I18n.t("Today's deal"), func() -> void:
			close_sheets()
			host.play_daily())
	_button(v, I18n.t("View the table"), close_sheets)
	if not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [FOREST, AMBER, IVORY])
	Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
