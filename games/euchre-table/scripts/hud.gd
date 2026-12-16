extends RefCounted
## Euchre Table heads-up display: header ("?" and Menu), team plaques with a ring
## per point to the target, seat chips with a ring per trick, the trump badge, the
## calling row (Order up / suit buttons / Pass / Alone), the status line and the
## action row (Undo, Hint, main key). Builds once; render() only updates. Reads
## the host's state; changes it only through the host's methods.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Pips = preload("res://scripts/pips.gd")
const TableLayout = preload("res://scripts/table.gd")

const FELT := Color("#1E2B45")
const ON_FELT := Color("#EAF1F7")
const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const US := Color("#1B5E8C")
const THEM := Color("#9A4A22")
const AMBER := Color("#E8A93C")
const AMBER_EDGE := Color("#8F5E10")
const PINE := Color("#2F7A5C")
const CHIP := Color("#2A3B5E")
const CARD_RED := Color("#B3261E")
const SHADOW := Color(0, 0, 0, 0.35)

var host = null
var built := false
var title_sub: Label
var help_btn: Button
var menu_btn: Button
var plaques: Array = []  # [{box, name, num, pips, stamp}]
var chips: Array = [null, null, null, null]  # per seat {box, name, pips}
var trump_badge: Control
var call_row: HBoxContainer
var order_btn: Button
var pass_btn: Button
var alone_btn: Button
var suit_btns: Array = []  # four buttons, index = suit
var status: Label
var undo_btn: Button
var hint_btn: Button
var key_btn: Button
var last_btn: Button
var last_icon: LastTrickIcon


func _init(h) -> void:
	host = h


func _ghost_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.25), 2),
		"hover": Look.box(CHIP, 24, ON_FELT, 2), "pressed": Look.box(AMBER, 24, AMBER_EDGE, 2),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2),
		"focus": Look.focus_ring(AMBER, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, host.f_ui_bold, 18)
	return b


func build_header(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, "Euchre Table", host.f_title, 28, ON_FELT)
	title.accessibility_name = "Euchre Table"
	title_sub = Look.label(titles, "", host.f_ui, 16, ON_FELT.darkened(0.1))
	help_btn = _ghost_button("?", "Help", 48)
	help_btn.add_theme_font_override("font", host.f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		host.motion.press(help_btn)
		host.sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost_button("Menu", "Open menu", 84)
	menu_btn.pressed.connect(func() -> void:
		host.motion.press(menu_btn)
		host.sheets.open_menu())
	row.add_child(menu_btn)


func build_scores(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	for t in 2:
		var col: Color = US if t == 0 else THEM
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", Look.box(IVORY, 12, col, 2, SHADOW, 6, Vector2(0, 3), Vector4(12, 6, 12, 6)))
		row.add_child(box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		box.add_child(v)
		var mid := HBoxContainer.new()
		v.add_child(mid)
		var name_l := Look.label(mid, "Us" if t == 0 else "Them", host.f_ui_bold, 16, col)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var stamp := Look.label(mid, "", host.f_title, 20, col, HORIZONTAL_ALIGNMENT_RIGHT, false)
		stamp.size_flags_horizontal = Control.SIZE_SHRINK_END
		stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stamp.visible = false
		var num := Look.label(mid, "0", host.f_num, 32, col, HORIZONTAL_ALIGNMENT_RIGHT, false)
		num.size_flags_horizontal = Control.SIZE_SHRINK_END
		var pips := Pips.new()
		pips.ink = INK
		pips.fill = col
		pips.dot = 8.0
		pips.label = "points"
		pips.custom_minimum_size = Vector2(0, 14)
		v.add_child(pips)
		plaques.append({"box": box, "name": name_l, "num": num, "pips": pips, "stamp": stamp})


func build_table(table: Control) -> void:
	var felt := Panel.new()
	felt.add_theme_stylebox_override("panel", Look.box(Color("#26375A"), 28, Color("#34496F"), 2, Color(0, 0, 0, 0.25), 10, Vector2(0, 4)))
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(felt)
	for s in [1, 2, 3]:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", Look.box(CHIP, 12, Color("#4A6491"), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 4, 8, 4)))
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.custom_minimum_size = Vector2(TableLayout.CHIP_W, 0)
		table.add_child(box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		box.add_child(v)
		var name_l := Look.label(v, host.seat_name(s), host.f_ui_bold, 16, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER)
		var pips := Pips.new()
		pips.ink = ON_FELT
		pips.fill = AMBER
		pips.dot = 8.0
		pips.label = "tricks"
		pips.font = host.f_num
		pips.custom_minimum_size = Vector2(0, 22)
		v.add_child(pips)
		chips[s] = {"box": box, "name": name_l, "pips": pips}
	trump_badge = TrumpBadge.new()
	trump_badge.ink = ON_FELT
	trump_badge.lit = AMBER
	trump_badge.font = host.f_num
	trump_badge.size = Vector2(44, 44)
	table.add_child(trump_badge)
	call_row = HBoxContainer.new()
	call_row.add_theme_constant_override("separation", 6)
	call_row.alignment = BoxContainer.ALIGNMENT_CENTER
	table.add_child(call_row)
	order_btn = _call_button("Order up", "Order up", 104)
	order_btn.pressed.connect(func() -> void:
		host.motion.press(order_btn)
		host.order_up())
	call_row.add_child(order_btn)
	for s in 4:
		var b := _call_button(R.GLYPHS[s], "Name %s" % R.SUIT_WORDS[s], 52)
		b.add_theme_color_override("font_color", CARD_RED if s in [1, 2] else INK)
		b.pressed.connect(func() -> void:
			host.motion.press(b)
			host.name_suit(s))
		call_row.add_child(b)
		suit_btns.append(b)
	pass_btn = _call_button("Pass", "Pass", 72)
	pass_btn.pressed.connect(func() -> void:
		host.motion.press(pass_btn)
		host.pass_call())
	call_row.add_child(pass_btn)
	alone_btn = _call_button("Alone", "Go alone", 76)
	alone_btn.toggle_mode = true
	alone_btn.pressed.connect(func() -> void:
		host.motion.press(alone_btn)
		host.toggle_alone())
	call_row.add_child(alone_btn)
	built = true


func _call_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 20 if text.length() == 1 else 18)
	_dress_call(b, false, false)
	return b


func _dress_call(b: Button, on: bool, suggested: bool) -> void:
	var fill := AMBER if on else IVORY
	var edge := INK if suggested else (AMBER_EDGE if on else Color("#9DB0CF"))
	var w := 3 if suggested or on else 1
	Look.dress(b, {"normal": Look.box(fill, 12, edge, w), "hover": Look.box(fill.lightened(0.05), 12, INK, 2),
		"pressed": Look.box(AMBER, 12, AMBER_EDGE, 2), "focus": Look.focus_ring(AMBER, 12), "ink": INK,
		"disabled": Look.box(Color("#3A4C73"), 12, Color("#3A4C73"), 1), "ink_disabled": ON_FELT}, host.f_ui_bold, 20 if b.text.length() == 1 else 18)


func build_status(page: VBoxContainer) -> void:
	status = Look.label(page, "", host.f_ui_bold, 18, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 30
	status.accessibility_name = "Status"


func build_actions(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	undo_btn = _ghost_button("Undo", "Undo", 84)
	undo_btn.pressed.connect(func() -> void:
		host.motion.press(undo_btn)
		host.undo())
	row.add_child(undo_btn)
	hint_btn = _ghost_button("Hint", "Hint", 84)
	hint_btn.pressed.connect(func() -> void:
		host.motion.press(hint_btn)
		host.hint())
	row.add_child(hint_btn)
	last_btn = _ghost_button("", "Last trick", 48)
	last_icon = LastTrickIcon.new()
	last_btn.add_child(last_icon)
	last_btn.pressed.connect(func() -> void:
		host.motion.press(last_btn)
		host.sheets.open_last_trick())
	row.add_child(last_btn)
	key_btn = Button.new()
	key_btn.custom_minimum_size = Vector2(0, 52)
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(key_btn, {"normal": Look.key(AMBER, 14, AMBER_EDGE, 4), "hover": Look.key(AMBER.lightened(0.08), 14, AMBER_EDGE, 4),
		"pressed": Look.box(AMBER_EDGE, 14, AMBER_EDGE, 1), "disabled": Look.box(Color("#3A4C73"), 14, Color("#3A4C73"), 1),
		"focus": Look.focus_ring(ON_FELT, 14), "ink": INK, "ink_disabled": ON_FELT}, host.f_ui_bold, 20)
	key_btn.pressed.connect(func() -> void:
		host.motion.press(key_btn)
		_on_key())
	row.add_child(key_btn)


func _on_key() -> void:
	match host.phase:
		"discard", "play":
			host.play_selected()
		"hand_end":
			host.next_hand()
		"finished":
			host.new_game()


func render() -> void:
	var phase: String = host.phase
	title_sub.text = "Hand %d · to %d" % [host.hand_no, host.target]
	for t in 2:
		var p: Dictionary = plaques[t]
		(p["num"] as Label).text = str(host.scores[t])
		(p["num"] as Label).accessibility_name = "%s score %d" % ["Us" if t == 0 else "Them", host.scores[t]]
		(p["pips"] as Pips).set_state(host.target, mini(int(host.scores[t]), host.target))
	var glyph: String = R.GLYPHS[host.trump] if host.trump >= 0 else ""
	var gcol := CARD_RED if host.trump in [1, 2] else ON_FELT
	for s in [1, 2, 3]:
		var out: bool = not R.active(s, host.alone_seat) and host.phase in ["play", "trick", "hand_end"]
		var mk: String = glyph if host.maker == s else ""
		(chips[s]["pips"] as Pips).mark_col = Color("#FF9A8F") if host.trump in [1, 2] else ON_FELT
		(chips[s]["pips"] as Pips).set_state(R.HAND_SIZE, host.tricks[s], mk, out)
	trump_badge.set_trump(host.trump, host.maker, host.alone_seat, host.up if host.calling() else -1)
	_render_calls()
	status.text = host.status_text()
	undo_btn.disabled = not host.can_undo()
	hint_btn.disabled = not host.can_hint()
	last_btn.disabled = not host.can_peek()
	last_icon.set_lit(not last_btn.disabled)
	key_btn.disabled = false
	key_btn.visible = true
	match phase:
		"call1", "call2":
			key_btn.text = "Waiting" if host.turn != 0 else "Choose"
			key_btn.disabled = true
			key_btn.visible = false
		"discard":
			key_btn.text = "Discard"
			key_btn.disabled = host.selected < 0
		"play", "trick":
			key_btn.text = "Play"
			key_btn.disabled = phase != "play" or host.turn != 0 or host.selected < 0
		"hand_end":
			key_btn.text = "Next hand"
		"finished":
			key_btn.text = "New game"
	key_btn.accessibility_name = key_btn.text


func _render_calls() -> void:
	var mine: bool = host.calling() and host.turn == 0
	call_row.visible = mine
	if not mine:
		return
	var r1: bool = host.phase == "call1"
	order_btn.visible = r1
	var h: Variant = host.hint_call
	_dress_call(order_btn, false, h is String and h == "order")
	for s in 4:
		var b: Button = suit_btns[s]
		b.visible = not r1 and s != R.suit(host.up)
		_dress_call(b, false, h is int and h == s)
	pass_btn.visible = not host.stuck()
	_dress_call(pass_btn, false, h is String and h == "pass")
	alone_btn.button_pressed = host.go_alone
	_dress_call(alone_btn, host.go_alone, false)


## The hand-end mark on each plaque: MADE or SET (makers who took 3 or more are
## MADE, euchred makers are SET, and the defenders show EUCHRE).
func stamp_hand(result: Dictionary) -> void:
	for t in 2:
		var p: Dictionary = plaques[t]
		var st: Label = p["stamp"]
		var maker_team: int = result["maker_team"]
		var text := ""
		var a11y := ""
		if t == maker_team:
			text = "SET" if result["euchred"] else "MADE"
			a11y = "%s %s" % ["Us" if t == 0 else "Them", "were euchred" if result["euchred"] else "made trump"]
		elif result["euchred"]:
			text = "EUCHRE"
			a11y = "%s euchred the callers" % ("Us" if t == 0 else "Them")
		st.text = text
		st.accessibility_name = a11y
		st.visible = text != ""
		if st.visible and not host.motion.reduced_motion:
			host.motion.pop(st, 1.0)
	var good: bool = (result["maker_team"] == 0 and not result["euchred"]) or (result["maker_team"] == 1 and result["euchred"])
	if not host.motion.reduced_motion and good:
		host.motion.sweep([plaques[0]["box"]], AMBER)


func clear_stamps() -> void:
	for p in plaques:
		(p["stamp"] as Label).visible = false


## Two overlapping card outlines: the "Last trick" icon. Drawn, not an image; the
## host sets ink (ON_FELT on the felt, INK on a sheet) and whether it is lit.
class LastTrickIcon:
	extends Control
	var ink := ON_FELT
	var lit := true
	var card := Vector2(18, 24)

	func _init() -> void:
		custom_minimum_size = Vector2(40, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func set_lit(on: bool) -> void:
		if on != lit:
			lit = on
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var col := ink if lit else ink.darkened(0.45)
		_card(c + Vector2(-4, -2), -0.2, col.darkened(0.35) if lit else col)
		_card(c + Vector2(4, 3), 0.16, col)

	func _card(center: Vector2, angle: float, col: Color) -> void:
		draw_set_transform(center, angle, Vector2.ONE)
		draw_style_box(Look.box(Color(0, 0, 0, 0), 4, col, 2), Rect2(-card * 0.5, card))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Round badge: hollow ring until trump is named, then the trump suit's glyph
## (filled amber). A small "1" ring under it when one player goes alone.
class TrumpBadge:
	extends Control
	var ink := Color.WHITE
	var lit := Color.YELLOW
	var font: Font = null
	var trump := -2
	var maker := -1
	var alone := -1
	var up := -1

	func set_trump(t: int, m: int, a: int, turned: int) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if t == trump and m == maker and a == alone and turned == up and accessibility_name != "":
			return
		trump = t
		maker = m
		alone = a
		up = turned
		if t < 0:
			accessibility_name = "Trump not named yet"
		else:
			accessibility_name = "Trump is %s%s" % [R.SUIT_WORDS[t], ", one player alone" if a >= 0 else ""]
		tooltip_text = accessibility_name
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		if trump >= 0:
			draw_circle(c, r, lit)
		draw_arc(c, r, 0, TAU, 32, lit if trump >= 0 else ink, 2.0, true)
		var f: Font = font if font != null else get_theme_default_font()
		if trump < 0:
			# Waiting: a hollow ring with a small inner ring, not a "?" (that is the Help button).
			draw_arc(c, r * 0.42, 0, TAU, 24, Color(ink, 0.55), 2.0, true)
		else:
			var g: String = R.GLYPHS[trump]
			var col := Color("#B3261E") if trump in [1, 2] else Color("#1C2230")
			var gs := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
			draw_string(f, c + Vector2(-gs.x * 0.5, 9), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, col)
		if alone >= 0:
			draw_circle(c + Vector2(r - 4, -r + 4), 7.0, Color("#1C2230"))
			draw_string(f, c + Vector2(r - 8, -r + 9), "1", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
