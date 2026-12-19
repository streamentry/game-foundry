extends RefCounted
## FreeCell Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, and "Why?" for the last hint), the menu and the deal-won sheet.

const R = preload("res://scripts/rules.gd")
const Daily = preload("res://scripts/daily.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const TargetMark = preload("res://scripts/target_mark.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")

const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const SOFT_INK := Color("#3F5560")
const TEAL := Color("#0E5566")
const CORAL := Color("#F08A5D")
const CORAL_EDGE := Color("#9A4A2B")
const LINE := Color("#C6D8DB")
const SHADOW := Color(0, 0, 0, 0.4)
const SLOT := Color("#14505F")
const SLOT_EDGE := Color("#7FB3BC")
const NO_HINT := "No hint used yet."

var host = null
var help_root: Control = null
var help_return: Control = null
var lang_btn: Button = null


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
	var fill := CORAL if primary else Color("#E3EEF0")
	Look.dress(b, {"normal": Look.key(fill, 12, CORAL_EDGE if primary else Color("#7FA0A8"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(CORAL, 12, CORAL_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


## Safety net for long or fallback-font text: no sheet text may widen the sheet past the
## screen. A column label or a full-width button or switch whose whole text would not fit
## wraps onto a second line instead of growing (never an ellipsis: every word stays). The step-downs above still keep text whole where the
## bundled fonts can measure it, and tests/test_locale.gd checks the result.
func _no_widen(root: Node) -> void:
	var budget: float = host.get_viewport_rect().size.x - 64.0
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		if c is Label and c.get_parent() is VBoxContainer and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			if c.get_combined_minimum_size().x > budget:
				(c as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		elif c is Button and not (c is CardFace) and (c as Button).text != "":
			var holder: Control = c.get_parent() as Control if c.get_parent() is HBoxContainer else c
			if holder.get_combined_minimum_size().x > budget:
				(c as Button).autowrap_mode = TextServer.AUTOWRAP_WORD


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
	_step(v, 1, I18n.t("Move every card up to the four foundations, each suit from Ace to King."), _illus_found())
	_step(v, 2, I18n.t("On the columns, build down: one rank lower, the other colour. Free cells hold one card each."), _illus_run())
	_step(v, 3, I18n.t("Tap a card, then tap where it goes. A run moves together if you have room."), null)
	Look.label(v, I18n.t("Key"), host.f_title, 22, INK)
	_key(v, _mini(R.deal(1)["cols"][0][0], true), I18n.t("Lifted card: selected, tap where it goes"))
	_key(v, _slot_icon("", false), I18n.t("Free cell: holds one card"))
	_key(v, _slot_icon("♥", false), I18n.t("Foundation: build a suit up from the Ace"))
	_key(v, _slot_icon("", true), I18n.t("Lit outline: where the hint puts the card"))
	_key(v, _target_icon(), I18n.t("Destination mark: where the selected card can go"))
	_key(v, _dashed(), I18n.t("Empty column: any card or run fits"))
	_key(v, _run_icon(), I18n.t("Run: alternating colours, one rank down"))
	Look.label(v, I18n.t("Why?"), host.f_title, 22, INK)
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	close.accessibility_name = I18n.t("Close")
	_focus_later(close)
	_no_widen(v)


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, CORAL_EDGE)
	num.custom_minimum_size.x = 22
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var l := Look.label(col, text, host.f_ui, 18, INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if art != null:
		col.add_child(art)


func _mini(c: int, lifted: bool = false) -> CardFace:
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], host.look)
	f.custom_minimum_size = Vector2(40, 56)
	f.lifted = lifted
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _illus_found() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for c in [0, 1, 2, 13, 26, 39]:  # clubs climbing, then each other ace: fits a 375-wide sheet
		row.add_child(_mini(c))
	return row


func _illus_run() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for c in [39 + 8, 26 + 7, 39 + 6]:  # 9 of spades, 8 of hearts, 7 of spades
		row.add_child(_mini(c))
	return row


func _run_icon() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", -22)
	for c in [39 + 6, 26 + 5]:
		row.add_child(_mini(c))
	return row


func _slot_icon(glyph: String, lit: bool) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(40, 56)
	p.add_theme_stylebox_override("panel", Look.box(SLOT, 6, CORAL if lit else SLOT_EDGE, 3 if lit else 1))
	if glyph != "":
		var l := Look.label(p, glyph, host.f_title, 26, SLOT_EDGE, HORIZONTAL_ALIGNMENT_CENTER)
		l.accessibility_name = I18n.t("Hearts")
	return p


func _target_icon() -> Control:
	var m := TargetMark.new()
	m.custom_minimum_size = Vector2(40, 56)
	m.color = TEAL
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


func _dashed() -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(40, 56)
	var sb := Look.box(Color(0, 0, 0, 0), 6, SOFT_INK, 2)
	p.add_theme_stylebox_override("panel", sb)
	return p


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
	Look.label(v, I18n.t("FreeCell Table"), host.f_title, 28, INK)
	_daily_block(v)
	if host.games_played > 0:
		var stats := I18n.t("Deals %d · won %d") % [host.games_played, host.games_won]
		if host.best_moves > 0:
			stats = I18n.t("Deals %d · won %d · best %d moves") % [host.games_played, host.games_won, host.best_moves]
		var stats_line := Look.label(v, stats, host.f_ui_bold, 18, INK)
		stats_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if host.games_won >= 1:
		var seals := HFlowContainer.new()  # wraps, so all seven seals fit a 375-wide sheet
		seals.name = "SealRow"
		seals.add_theme_constant_override("h_separation", 8)
		seals.add_theme_constant_override("v_separation", 6)
		v.add_child(seals)
		for m in Milestones.earned(host.games_won):
			var s := Seal.new()
			var a11y := I18n.t("Seal: 1 deal won") if m == 1 else I18n.t("Seal: %d deals won") % m
			s.setup(m, 42.0, host.f_num, false, a11y)
			seals.add_child(s)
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
	v.add_child(_switch("AutoHomeToggle", I18n.t("Send safe cards home"), host.auto_home, func(on: bool) -> void:
		host.auto_home = on
		host.persist()))
	v.add_child(_switch("TargetsToggle", I18n.t("Show where cards fit"), host.show_targets, func(on: bool) -> void:
		host.show_targets = on
		host.persist()
		host.render()))
	Feedback.attach_toggles(host)
	_localize_kit(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_button(row, I18n.t("New deal"), func() -> void:
		close_sheets()
		host.next_deal() if host.daily_day < 0 else host.new_deal(host.home_deal + 1))
	_button(row, I18n.t("Start over"), func() -> void:
		close_sheets()
		host.restart_deal())
	_fit_row(row)
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 8)
	v.add_child(pick)
	_button(pick, I18n.t("Previous deal"), func() -> void:
		close_sheets()
		host.previous_deal())
	lang_btn = _button(v, I18n.t("Language: %s") % I18n.name_of(host.lang), func() -> void:
		open_language())
	if focus_language:
		_focus_later(lang_btn)
	Look.label(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), host.f_ui, 16, SOFT_INK)
	_button(v, I18n.t("Close"), _close_and_return, true)
	_no_widen(v)


## Today's deal button and the week row: seven dots, a filled dot with a tick for each
## daily deal cleared, an open ring for the rest, today underlined. No streak count.
func _daily_block(v: VBoxContainer) -> void:
	var cleared: bool = host.daily_cleared_today()
	var label := I18n.t("Today's deal · cleared") if cleared else I18n.t("Today's deal")
	var b := _button(v, label, func() -> void:
		close_sheets()
		host.play_daily(), not cleared and host.daily_day != host.today())
	b.name = "DailyButton"
	var marks: Array = Daily.week(host.daily_cleared, host.today())
	var row := WeekRow.new()
	row.name = "WeekRow"
	row.marks = marks
	row.custom_minimum_size = Vector2(0, 34)
	row.accessibility_name = I18n.t("This week: %d of 7 daily deals cleared") % marks.count(true)
	v.add_child(row)


class WeekRow extends Control:
	var marks: Array = []

	func _draw() -> void:
		var n := marks.size()
		if n == 0:
			return
		var r := 11.0
		var gap := 14.0
		var w := n * r * 2.0 + (n - 1) * gap
		var x0 := (size.x - w) * 0.5 + r
		var cy := r + 2.0
		for i in n:
			var c := Vector2(x0 + i * (r * 2.0 + gap), cy)
			if marks[i]:
				draw_circle(c, r, TEAL)
				draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1.5, 4), c + Vector2(5.5, -4.5)]), IVORY, 2.5, true)
			else:
				draw_arc(c, r - 1.0, 0.0, TAU, 32, SOFT_INK, 2.0, true)
			if i == n - 1:
				draw_line(c + Vector2(-r, r + 6), c + Vector2(r, r + 6), CORAL_EDGE, 3.0)


## Steps the button text of a row down (never below 16 px) until the row fits the sheet.
func _fit_row(row: Container) -> void:
	var budget: float = host.get_viewport_rect().size.x - 64.0
	var fs := 18
	while fs > 16 and _row_width(row) > budget:
		fs -= 1
		for b in row.get_children():
			(b as Button).add_theme_font_size_override("font_size", fs)


func _row_width(row: Container) -> float:
	var w := 0.0
	for b in row.get_children():
		w += (b as Control).get_combined_minimum_size().x
	return w + 8.0 * maxf(row.get_child_count() - 1, 0)


## The language picker: "Phone setting" first, then each language with a loaded translation in
## its own name. Choosing one saves it, redraws the whole screen and returns to the menu.
func open_language() -> void:
	help_return = host.menu_btn
	var v := _sheet()
	Look.label(v, I18n.t("Language"), host.f_title, 28, INK)
	for code in [""] + I18n.available():
		var choice: String = code
		var chosen: bool = host.lang == choice
		var b := _button(v, I18n.name_of(choice), func() -> void:
			host.set_language(choice)
			host.relocalize()
			host.sheets.open_menu(true), chosen)
		if chosen:
			b.accessibility_name = I18n.name_of(choice) + I18n.t(", chosen")
	_button(v, I18n.t("Back"), func() -> void:
		host.sheets.open_menu(true))
	_no_widen(v)


## The kit adds its sound, vibration, larger text and contrast switches from English keys:
## let Godot translate their text and translate what a screen reader says.
func _localize_kit(v: Node) -> void:
	var kit: Array = v.find_children("Feedback*Toggle", "BaseButton", true, false)
	kit.append_array(v.find_children("Display*Toggle", "BaseButton", true, false))
	for n in kit:
		var b := n as BaseButton
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
		b.accessibility_name = I18n.t(b.accessibility_name)
		b.accessibility_description = I18n.t(b.accessibility_description)


## A switch label steps down (never below 16 px) until it fits the sheet's width.
func _fit_switch(b: CheckButton) -> void:
	var budget: float = host.get_viewport_rect().size.x - 64.0
	var fs := 18
	while fs > 16 and b.get_combined_minimum_size().x > budget:
		fs -= 1
		b.add_theme_font_size_override("font_size", fs)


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
	_fit_switch(b)
	Look.dress_switch(b, TEAL, Color("#9AB5BA"), IVORY)
	b.toggled.connect(cb)
	return b


# ── milestone seal ──────────────────────────────────────────────────────────
## A wax-seal badge for a milestone of won deals: a scalloped disc with an inner ring and the
## mark number. Animated once (0.6 to 1.0 scale) unless reduced motion is on.
class Seal extends Control:
	var mark := 1
	var dia := 72.0
	var font: Font = null

	func setup(m: int, px: float, f: Font, animate: bool, a11y: String) -> void:
		mark = m
		dia = px
		font = f
		custom_minimum_size = Vector2(px, px)
		size = Vector2(px, px)
		pivot_offset = Vector2(px, px) * 0.5
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessibility_name = a11y
		add_to_group("seal")
		if animate:
			scale = Vector2(0.6, 0.6)
			_animate_in.call_deferred()

	func _animate_in() -> void:
		if not is_inside_tree():
			scale = Vector2.ONE
			return
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var c := Vector2(dia, dia) * 0.5
		var r := dia * 0.5 - 2.0
		var pts := PackedVector2Array()
		var n := 160
		for i in n:
			var t := TAU * float(i) / float(n)
			pts.append(c + Vector2(cos(t), sin(t)) * r * (0.94 + 0.06 * cos(16.0 * t)))
		draw_colored_polygon(pts, CORAL_EDGE)
		var txt := str(mark)
		if dia >= 48.0:
			draw_arc(c, r * 0.78, 0.0, TAU, 64, IVORY, 2.0, true)
		if font != null:
			var fs := 16 if dia < 48.0 else (20 if txt.length() >= 3 else 26)
			draw_string(font, Vector2(0.0, c.y + fs * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, dia, fs, IVORY)


# ── deal won ────────────────────────────────────────────────────────────────
func show_win() -> void:
	if not host.done:
		return
	var v := _sheet(false)
	var daily: bool = host.daily_day >= 0
	var title := Look.label(v, I18n.t("Daily deal cleared") if daily else I18n.t("Deal %d cleared") % host.deal_no, host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	Look.label(v, I18n.t("%d moves") % host.moves, host.f_num, 40, TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	if host.last_seal > 0:
		var dia := 72.0 if host.get_viewport_rect().size.y >= 760.0 else 60.0
		var seal := Seal.new()
		seal.setup(host.last_seal, dia, host.f_num, not host.motion.reduced_motion, Milestones.line(host.last_seal))
		seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(seal)
		var seal_line := Look.label(v, Milestones.line(host.last_seal), host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
		seal_line.name = "SealLine"
	if host.games_played > 0:
		var won_line := Look.label(v, I18n.t("Deals %d · won %d") % [host.games_played, host.games_won], host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
		won_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if daily:
		var row := WeekRow.new()
		row.marks = Daily.week(host.daily_cleared, host.today())
		row.custom_minimum_size = Vector2(0, 34)
		row.accessibility_name = I18n.t("This week: %d of 7 daily deals cleared") % row.marks.count(true)
		v.add_child(row)
	var nx := _button(v, I18n.t("Back to your deals") if daily else I18n.t("Next deal"), func() -> void:
		close_sheets()
		host.next_deal(), true)
	_focus_later(nx)
	if not daily and not host.daily_cleared_today():
		_button(v, I18n.t("Today's deal"), func() -> void:
			close_sheets()
			host.play_daily())
	_button(v, I18n.t("View the table"), close_sheets)
	_no_widen(v)
	if not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [TEAL, CORAL, IVORY])
	Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
