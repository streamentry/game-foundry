extends RefCounted
## Spades Table heads-up display: header ("?" and Menu), team plaques, seat chips
## around the table, the spades-broken badge, the bid pad, the status line and the
## action row (Undo, Hint, main key). Builds once; render() only updates. Reads
## the host's state; changes it only through the host's methods.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Pips = preload("res://scripts/pips.gd")
const TableLayout = preload("res://scripts/table.gd")
const Display = preload("res://scripts/kit/display.gd")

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
var last_btn: Button
var last_icon: LastTrickIcon


func _init(h) -> void:
	host = h


func _ghost_button(text: String, a11y: String, w: float, max_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The button grows to fit its word (up to max_w), so a long word never breaks mid-word;
	# one step down to 16 px, then anything longer wraps inside the button instead of widening the page.
	var cap := maxf(w, max_w)
	var fs := 18
	var text_w: float = (host.f_ui_bold as Font).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if text_w + 26.0 > cap:
		fs = 16
		text_w = (host.f_ui_bold as Font).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	b.custom_minimum_size.x = clampf(ceilf(text_w) + 26.0, w, cap)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.25), 2),
		"hover": Look.box(CHIP, 24, ON_FELT, 2), "pressed": Look.box(BRASS, 24, BRASS_EDGE, 2),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2),
		"focus": Look.focus_ring(BRASS, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, host.f_ui_bold, fs)
	return b


func build_header(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, I18n.t("Spades Table"), host.f_title, 28, ON_FELT)
	title.accessibility_name = I18n.t("Spades Table")
	title_sub = Look.label(titles, "", host.f_ui, 16, ON_FELT.darkened(0.1))
	help_btn = _ghost_button("?", I18n.t("Help"), 48)
	help_btn.add_theme_font_override("font", host.f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		host.motion.press(help_btn)
		host.sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost_button(I18n.t("Menu"), I18n.t("Open menu"), 84, 136)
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
		var name_l := Look.label(top, I18n.t("Us") if t == 0 else I18n.t("Them"), host.f_ui_bold, 16, col, HORIZONTAL_ALIGNMENT_LEFT, false)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_clip_name(name_l)
		var sq := ColorRect.new()
		sq.color = Color("#B3261E")
		sq.custom_minimum_size = Vector2(9, 9)
		sq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(sq)
		var bags_l := Look.label(top, "", host.f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		bags_l.size_flags_horizontal = Control.SIZE_SHRINK_END
		var mid := HBoxContainer.new()
		v.add_child(mid)
		var num := Look.label(mid, "0", host.f_num, 32, col, HORIZONTAL_ALIGNMENT_LEFT, false)
		# MADE or SET (or a longer translation) wraps inside the plaque instead of widening the page.
		var stamp := Look.label(mid, "", host.f_title, 20, col, HORIZONTAL_ALIGNMENT_RIGHT)
		# It takes the room beside the score, so a long word steps down in size and only
		# wraps at a space; it never wraps one letter per line.
		stamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stamp.autowrap_mode = TextServer.AUTOWRAP_WORD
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
		var name_l := Look.label(v, host.seat_name(s), host.f_ui_bold, 16, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER, false)
		_clip_name(name_l)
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
		b.text = I18n.t("Nil") if n == 0 else str(n)
		b.accessibility_name = I18n.t("Bid Nil") if n == 0 else I18n.t("Bid %d") % n
		b.custom_minimum_size = Vector2(44, 44)
		b.toggle_mode = false
		b.pressed.connect(func() -> void:
			host.motion.press(b)
			host.pick_bid(n))
		bid_pad.add_child(b)
		bid_buttons.append(b)
	built = true


## A long name in some languages ends in "…" rather than widening its box; the
## accessibility name keeps the full text.
func _clip_name(l: Label) -> void:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.x = 1
	l.accessibility_name = l.text


func _dress_bid(b: Button, picked: bool, suggested: bool) -> void:
	var fill := BRASS if picked else IVORY
	var edge := INK if suggested else (BRASS_EDGE if picked else Color("#9DB7B2"))
	var w := 3 if suggested or picked else 1
	Look.dress(b, {"normal": Look.box(fill, 10, edge, w), "hover": Look.box(fill.lightened(0.05), 10, INK, 2),
		"pressed": Look.box(BRASS, 10, BRASS_EDGE, 2), "focus": Look.focus_ring(BRASS, 10), "ink": INK}, host.f_ui_bold, 16 if b.text == "Nil" else 18)


func build_status(page: VBoxContainer) -> void:
	status = Look.label(page, "", host.f_ui_bold, 18, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 30
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.accessibility_name = I18n.t("Status")


func build_actions(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	page.add_child(row)
	undo_btn = _ghost_button(I18n.t("Undo"), I18n.t("Undo"), 80, 112)
	undo_btn.pressed.connect(func() -> void:
		host.motion.press(undo_btn)
		host.undo())
	row.add_child(undo_btn)
	hint_btn = _ghost_button(I18n.t("Hint"), I18n.t("Hint"), 80, 112)
	hint_btn.pressed.connect(func() -> void:
		host.motion.press(hint_btn)
		host.hint())
	row.add_child(hint_btn)
	last_btn = _ghost_button("", I18n.t("Last trick"), 44)
	last_icon = LastTrickIcon.new()
	last_btn.add_child(last_icon)
	last_btn.pressed.connect(func() -> void:
		host.motion.press(last_btn)
		host.sheets.open_last_trick())
	row.add_child(last_btn)
	key_btn = Button.new()
	key_btn.custom_minimum_size = Vector2(0, 52)
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	title_sub.text = I18n.t("Hand %d · to %d") % [host.hand_no, host.target]
	for t in 2:
		var p: Dictionary = plaques[t]
		(p["num"] as Label).text = str(host.scores[t])
		(p["num"] as Label).accessibility_name = I18n.t("%s score %d") % [I18n.t("Us") if t == 0 else I18n.t("Them"), host.scores[t]]
		(p["bags"] as Label).text = str(host.bags[t])
		(p["bags"] as Label).accessibility_name = I18n.t("%d bags") % host.bags[t]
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
	last_btn.disabled = not host.can_peek()
	last_icon.set_lit(host.can_peek())
	hint_btn.disabled = not ((phase == "bid" or phase == "play") and host.turn == 0)
	key_btn.disabled = false
	match phase:
		"bid":
			key_btn.text = I18n.t("Bid %s") % (I18n.t("Nil") if host.bid_pick == 0 else str(host.bid_pick)) if host.bid_pick >= 0 else I18n.t("Pick a bid")
			key_btn.disabled = host.turn != 0 or host.bid_pick < 0
		"play", "trick":
			key_btn.text = I18n.t("Play")
			key_btn.disabled = phase != "play" or host.turn != 0 or host.selected < 0
		"hand_end":
			key_btn.text = I18n.t("Next hand")
		"finished":
			key_btn.text = I18n.t("New game")
	key_btn.accessibility_name = key_btn.text
	_fit_key_text()


## The key button keeps one line where it can: 20 px, then down to the 16 px floor; only
## then does a long translation wrap (two 16 px lines still fit the 52 px button).
func _fit_key_text() -> void:
	var room := key_btn.size.x - 28.0
	if room <= 0.0:
		return
	var f := host.f_ui_bold as Font
	var scale: float = Display.LARGE_SCALE if Display.large_text else 1.0
	var fs := int(round(20 * scale))
	while fs > 16 and f.get_string_size(key_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	key_btn.set_meta(&"_display_px", maxi(16, int(round(fs / scale))))
	key_btn.add_theme_font_size_override("font_size", fs)


## The hand-end mark on each plaque: MADE or SET.
func stamp_hand(result: Dictionary) -> void:
	for t in 2:
		var p: Dictionary = plaques[t]
		var st: Label = p["stamp"]
		var made: bool = result["made"][t]
		st.text = I18n.t("MADE") if made else I18n.t("SET")
		st.accessibility_name = (I18n.t("%s made the bid") if made else I18n.t("%s were set")) % (I18n.t("Us") if t == 0 else I18n.t("Them"))
		st.visible = true
		_fit_stamp.call_deferred(st, p["num"])
		if not host.motion.reduced_motion:
			host.motion.pop(st, 1.0)
	if not host.motion.reduced_motion and result["made"][0]:
		host.motion.sweep([plaques[0]["box"]], BRASS)


## Steps the stamp from 20 px down to 16 px when the word is wider than the room beside
## the score (for example Russian "ВЫПОЛНЕНО").
func _fit_stamp(st: Label, num: Label) -> void:
	var room: float = st.get_parent().size.x - num.size.x - 8.0
	if room <= 0.0:
		return
	var font := host.f_title as Font
	var scale: float = Display.LARGE_SCALE if Display.large_text else 1.0
	var fs := int(round(20 * scale))
	while fs > 16 and font.get_string_size(st.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	st.set_meta(&"_display_px", maxi(16, int(round(fs / scale))))
	st.add_theme_font_size_override("font_size", fs)


func clear_stamps() -> void:
	for p in plaques:
		(p["stamp"] as Label).visible = false


## Last-trick icon: two overlapping card outlines and a small curved arrow.
class LastTrickIcon:
	extends Control
	var ink := ON_FELT
	var lit := true
	var card := Vector2(16, 22)

	func _init() -> void:
		custom_minimum_size = Vector2(28, 28)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func set_lit(on: bool) -> void:
		if on != lit:
			lit = on
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var col := ink if lit else ink.darkened(0.45)
		_card(c + Vector2(-3, -3), -0.2, col)
		_card(c + Vector2(4, 2), 0.16, col)
		draw_arc(c + Vector2(0, 11), 9.0, PI * 1.15, PI * 1.85, 16, col, 2.0, true)

	func _card(center: Vector2, angle: float, col: Color) -> void:
		draw_set_transform(center, angle, Vector2.ONE)
		draw_style_box(Look.box(Color(0, 0, 0, 0), 3, col, 2), Rect2(-card * 0.5, card))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
		accessibility_name = I18n.t("Spades broken") if on else I18n.t("Spades not broken yet")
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
