extends RefCounted
## Spades Table heads-up display: header ("?" and Menu), team plaques, seat chips
## around the table, the spades-broken badge, the bid pad, the status line and the
## action row (Undo, Hint, main key). Builds once; render() only updates. Reads
## the host's state; changes it only through the host's methods.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Pips = preload("res://scripts/pips.gd")
const TableLayout = preload("res://scripts/table.gd")

const FELT := Color("#1D393E")
const ON_FELT := Color("#EAF1EC")
const IVORY := Color("#FBF7EE")
const INK := Color("#1E2629")
const US := Color("#1D6A85")
const THEM := Color("#A4502A")
const COPPER := Color("#D9894A")
const COPPER_EDGE := Color("#8E4F22")
const BRASS := Color("#F2C14E")
const BRASS_EDGE := Color("#9C7417")
const CHIP := Color("#2A4C52")
const SHADOW := Color(0, 0, 0, 0.35)

var host = null
var built := false
var title_sub: Label
var help_btn: Button
var menu_btn: Button
var plaques: Array = []  # [{box, name, num, pips, bags, stamp}]
var chips: Array = [null, null, null, null]  # per seat {box, name, pips}
var spade_badge: Control
var bid_pad: GridContainer
var bid_buttons: Array = []
var status: Label
var undo_btn: Button
var hint_btn: Button
var key_btn: Button


func _init(h) -> void:
	host = h


func _ghost_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.25), 2),
		"hover": Look.box(CHIP, 24, ON_FELT, 2), "pressed": Look.box(BRASS, 24, BRASS_EDGE, 2),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2),
		"focus": Look.focus_ring(BRASS, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, host.f_ui_bold, 18)
	return b


func build_header(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, "Spades Table", host.f_title, 28, ON_FELT)
	title.accessibility_name = "Spades Table"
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
		var top := HBoxContainer.new()
		v.add_child(top)
		var name_l := Look.label(top, "Us" if t == 0 else "Them", host.f_ui_bold, 16, col)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sq := ColorRect.new()
		sq.color = Color("#B3261E")
		sq.custom_minimum_size = Vector2(9, 9)
		sq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(sq)
		var bags_l := Look.label(top, "", host.f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_RIGHT, false)
		bags_l.size_flags_horizontal = Control.SIZE_SHRINK_END
		var mid := HBoxContainer.new()
		v.add_child(mid)
		var num := Look.label(mid, "0", host.f_num, 32, col, HORIZONTAL_ALIGNMENT_LEFT, false)
		var stamp := Look.label(mid, "", host.f_title, 20, col, HORIZONTAL_ALIGNMENT_RIGHT, false)
		stamp.size_flags_horizontal = Control.SIZE_SHRINK_END
		stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stamp.visible = false
		var pips := Pips.new()
		pips.ink = INK
		pips.fill = col
		pips.bad = Color("#B3261E")
		pips.font = host.f_ui_bold
		pips.custom_minimum_size = Vector2(0, 14)
		v.add_child(pips)
		plaques.append({"box": box, "name": name_l, "num": num, "pips": pips, "bags": bags_l, "stamp": stamp})


func build_table(table: Control) -> void:
	var felt := Panel.new()
	felt.add_theme_stylebox_override("panel", Look.box(Color("#24474D"), 28, Color("#2F5A61"), 2, Color(0, 0, 0, 0.25), 10, Vector2(0, 4)))
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(felt)
	for s in [1, 2, 3]:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", Look.box(CHIP, 12, Color("#3F6B72"), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 4, 8, 4)))
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.custom_minimum_size = Vector2(TableLayout.CHIP_W, 0)
		table.add_child(box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		box.add_child(v)
		var name_l := Look.label(v, host.seat_name(s), host.f_ui_bold, 16, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER)
		var pips := Pips.new()
		pips.ink = ON_FELT
		pips.fill = BRASS
		pips.font = host.f_ui_bold
		pips.custom_minimum_size = Vector2(0, 22)
		v.add_child(pips)
		chips[s] = {"box": box, "name": name_l, "pips": pips}
	spade_badge = SpadeBadge.new()
	spade_badge.ink = ON_FELT
	spade_badge.lit = BRASS
	spade_badge.font = host.f_num
	spade_badge.size = Vector2(36, 36)
	table.add_child(spade_badge)
	bid_pad = GridContainer.new()
	bid_pad.columns = 7
	bid_pad.add_theme_constant_override("h_separation", 6)
	bid_pad.add_theme_constant_override("v_separation", 6)
	table.add_child(bid_pad)
	for n in 14:
		var b := Button.new()
		b.text = "Nil" if n == 0 else str(n)
		b.accessibility_name = "Bid Nil" if n == 0 else "Bid %d" % n
		b.custom_minimum_size = Vector2(44, 44)
		b.toggle_mode = false
		b.pressed.connect(func() -> void:
			host.motion.press(b)
			host.pick_bid(n))
		bid_pad.add_child(b)
		bid_buttons.append(b)
	built = true


func _dress_bid(b: Button, picked: bool, suggested: bool) -> void:
	var fill := BRASS if picked else IVORY
	var edge := INK if suggested else (BRASS_EDGE if picked else Color("#9DB7B2"))
	var w := 3 if suggested or picked else 1
	Look.dress(b, {"normal": Look.box(fill, 10, edge, w), "hover": Look.box(fill.lightened(0.05), 10, INK, 2),
		"pressed": Look.box(BRASS, 10, BRASS_EDGE, 2), "focus": Look.focus_ring(BRASS, 10), "ink": INK}, host.f_ui_bold, 16 if b.text == "Nil" else 18)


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
	key_btn = Button.new()
	key_btn.custom_minimum_size = Vector2(0, 52)
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(key_btn, {"normal": Look.key(COPPER, 14, COPPER_EDGE, 4), "hover": Look.key(COPPER.lightened(0.08), 14, COPPER_EDGE, 4),
		"pressed": Look.box(COPPER_EDGE, 14, COPPER_EDGE, 1), "disabled": Look.box(Color("#3F6166"), 14, Color("#3F6166"), 1),
		"focus": Look.focus_ring(ON_FELT, 14), "ink": INK, "ink_disabled": ON_FELT}, host.f_ui_bold, 20)
	key_btn.pressed.connect(func() -> void:
		host.motion.press(key_btn)
		_on_key())
	row.add_child(key_btn)


func _on_key() -> void:
	match host.phase:
		"bid":
			host.confirm_bid()
		"play":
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
		(p["bags"] as Label).text = str(host.bags[t])
		(p["bags"] as Label).accessibility_name = "%d bags" % host.bags[t]
		var b0: int = host.bids[t]
		var b1: int = host.bids[t + 2]
		var team_bid := -1 if b0 < 0 or b1 < 0 else R.contract(host.bids, t)
		var took := R.counted_tricks(host.bids, host.tricks, t) if team_bid >= 0 else 0
		if team_bid == 0:
			team_bid = -1
		(p["pips"] as Pips).set_state(team_bid if phase != "hand_end" or team_bid > 0 else -1, took)
	for s in [1, 2, 3]:
		(chips[s]["pips"] as Pips).set_state(host.bids[s], host.tricks[s])
	spade_badge.set_broken(host.broken)
	var bidding: bool = phase == "bid" and host.turn == 0
	bid_pad.visible = bidding
	for n in 14:
		var b: Button = bid_buttons[n]
		_dress_bid(b, host.bid_pick == n, false)
	status.text = host.status_text()
	undo_btn.disabled = not host.can_undo()
	hint_btn.disabled = not ((phase == "bid" or phase == "play") and host.turn == 0)
	key_btn.disabled = false
	match phase:
		"bid":
			key_btn.text = "Bid %s" % ("Nil" if host.bid_pick == 0 else str(host.bid_pick)) if host.bid_pick >= 0 else "Pick a bid"
			key_btn.disabled = host.turn != 0 or host.bid_pick < 0
		"play", "trick":
			key_btn.text = "Play"
			key_btn.disabled = phase != "play" or host.turn != 0 or host.selected < 0
		"hand_end":
			key_btn.text = "Next hand"
		"finished":
			key_btn.text = "New game"
	key_btn.accessibility_name = key_btn.text


## The hand-end mark on each plaque: MADE or SET.
func stamp_hand(result: Dictionary) -> void:
	for t in 2:
		var p: Dictionary = plaques[t]
		var st: Label = p["stamp"]
		var made: bool = result["made"][t]
		st.text = "MADE" if made else "SET"
		st.accessibility_name = "%s %s" % ["Us" if t == 0 else "Them", "made the bid" if made else "were set"]
		st.visible = true
		if not host.motion.reduced_motion:
			host.motion.pop(st, 1.0)
	if not host.motion.reduced_motion and result["made"][0]:
		host.motion.sweep([plaques[0]["box"]], BRASS)


func clear_stamps() -> void:
	for p in plaques:
		(p["stamp"] as Label).visible = false


## Round badge: hollow ring before spades are broken, filled once they are.
class SpadeBadge:
	extends Control
	var ink := Color.WHITE
	var lit := Color.YELLOW
	var font: Font = null
	var broken := false

	func set_broken(on: bool) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if on == broken and accessibility_name != "":
			return
		broken = on
		accessibility_name = "Spades broken" if on else "Spades not broken yet"
		tooltip_text = accessibility_name
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		if broken:
			draw_circle(c, r, lit)
		draw_arc(c, r, 0, TAU, 32, lit if broken else ink, 2.0, true)
		var f: Font = font if font != null else get_theme_default_font()
		var gs := f.get_string_size("♠", HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		draw_string(f, c + Vector2(-gs.x * 0.5, 8), "♠", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#1E2629") if broken else Color(ink, 0.8))
