extends RefCounted
## FreeCell Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, and "Why?" for the last hint), the menu and the deal-won sheet.

const R = preload("res://scripts/rules.gd")
const Daily = preload("res://scripts/daily.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")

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
	Look.label(v, "How to play", host.f_title, 28, INK)
	_step(v, 1, "Move every card up to the four foundations, each suit from Ace to King.", _illus_found())
	_step(v, 2, "On the columns, build down: one rank lower, the other colour. Free cells hold one card each.", _illus_run())
	_step(v, 3, "Tap a card, then tap where it goes. A run moves together if you have room.", null)
	Look.label(v, "Key", host.f_title, 22, INK)
	_key(v, _mini(R.deal(1)["cols"][0][0], true), "Lifted card: selected, tap where it goes")
	_key(v, _slot_icon("", false), "Free cell: holds one card")
	_key(v, _slot_icon("♥", false), "Foundation: build a suit up from the Ace")
	_key(v, _slot_icon("", true), "Lit outline: where the hint puts the card")
	_key(v, _dashed(), "Empty column: any card or run fits")
	_key(v, _run_icon(), "Run: alternating colours, one rank down")
	Look.label(v, "Why?", host.f_title, 22, INK)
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
	for c in [0, 1, 2, 13, 14, 26, 39]:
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
		l.accessibility_name = "Hearts"
	return p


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
func open_menu() -> void:
	help_return = host.menu_btn
	var v := _sheet()
	Look.label(v, "FreeCell Table", host.f_title, 28, INK)
	_daily_block(v)
	if host.games_played > 0:
		var best := " · best %d moves" % host.best_moves if host.best_moves > 0 else ""
		Look.label(v, "Deals %d · won %d%s" % [host.games_played, host.games_won, best], host.f_ui_bold, 18, INK)
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	v.add_child(_switch("FourColourToggle", "Four-colour suits", host.four_colour, func(on: bool) -> void:
		host.four_colour = on
		host.look["four_color"] = on
		for f in host.faces.values():
			(f as CardFace).queue_redraw()
		host.persist()))
	v.add_child(_switch("AutoHomeToggle", "Send safe cards home", host.auto_home, func(on: bool) -> void:
		host.auto_home = on
		host.persist()))
	Feedback.attach_toggles(host)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_button(row, "New deal", func() -> void:
		close_sheets()
		host.next_deal() if host.daily_day < 0 else host.new_deal(host.home_deal + 1))
	_button(row, "Start over", func() -> void:
		close_sheets()
		host.restart_deal())
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 8)
	v.add_child(pick)
	_button(pick, "Previous deal", func() -> void:
		close_sheets()
		host.previous_deal())
	Look.label(v, "No ads, no account, no tracking. Plays offline.", host.f_ui, 16, SOFT_INK)
	_button(v, "Close", _close_and_return, true)


## Today's deal button and the week row: seven dots, a filled dot with a tick for each
## daily deal cleared, an open ring for the rest, today underlined. No streak count.
func _daily_block(v: VBoxContainer) -> void:
	var cleared: bool = host.daily_cleared_today()
	var label := "Today's deal · cleared" if cleared else "Today's deal"
	var b := _button(v, label, func() -> void:
		close_sheets()
		host.play_daily(), not cleared and host.daily_day != host.today())
	b.name = "DailyButton"
	var marks: Array = Daily.week(host.daily_cleared, host.today())
	var row := WeekRow.new()
	row.name = "WeekRow"
	row.marks = marks
	row.custom_minimum_size = Vector2(0, 34)
	row.accessibility_name = "This week: %d of 7 daily deals cleared" % marks.count(true)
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
	Look.dress_switch(b, TEAL, Color("#9AB5BA"), IVORY)
	b.toggled.connect(cb)
	return b


# ── deal won ────────────────────────────────────────────────────────────────
func show_win() -> void:
	if not host.done:
		return
	var v := _sheet(false)
	var daily: bool = host.daily_day >= 0
	var title := Look.label(v, "Daily deal cleared" if daily else "Deal %d cleared" % host.deal_no, host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	Look.label(v, "%d moves" % host.moves, host.f_num, 40, TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	if host.games_played > 0:
		Look.label(v, "Deals %d · won %d" % [host.games_played, host.games_won], host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if daily:
		var row := WeekRow.new()
		row.marks = Daily.week(host.daily_cleared, host.today())
		row.custom_minimum_size = Vector2(0, 34)
		row.accessibility_name = "This week: %d of 7 daily deals cleared" % row.marks.count(true)
		v.add_child(row)
	var nx := _button(v, "Back to your deals" if daily else "Next deal", func() -> void:
		close_sheets()
		host.next_deal(), true)
	_focus_later(nx)
	if not daily and not host.daily_cleared_today():
		_button(v, "Today's deal", func() -> void:
			close_sheets()
			host.play_daily())
	_button(v, "View the table", close_sheets)
	if not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [TEAL, CORAL, IVORY])
	Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
