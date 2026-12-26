extends RefCounted
## TriPeaks Table board: three overlapping peaks of 3, 6, 9 and 10 cards, with the stock,
## the pile card and the run pips under them. Positions come from the board width, so the
## same code fits a phone, a tablet and a landscape window. The host owns all state.
## Cards are at least 44 px wide; in a row neighbours overlap by a few pixels and the
## card on the right sits on top, so every card is a whole tappable rectangle.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const I18n = preload("res://scripts/i18n.gd")

const GLIDE_S := 0.2
const PIP_COUNT := 10
const PIP_SIZE := 12.0
const PIP_GAP := 6.0
const MIN_CARD := 44.0
const MAX_WIDTH := 560.0


## Three soft peak silhouettes behind the cards. Pure decoration; ignores taps.
class PeaksArt extends Control:
	var fills := [Color("#164534"), Color("#1A4F3C"), Color("#164534")]
	var rim := Color("#2A6A52")
	var peaks: Array = []  # each [apex, left_base, right_base] in local pixels

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for k in peaks.size():
			var p: Array = peaks[k]
			draw_colored_polygon(PackedVector2Array([p[0], p[2], p[1]]), fills[k % fills.size()])
			draw_polyline(PackedVector2Array([p[1], p[0], p[2]]), rim, 2.0, true)


## Ten pips that fill as the run of tableau plays grows. Filled = lit, hollow = empty.
class PipStrip extends Control:
	const PIPS := 10
	const SIZE := 12.0
	const GAP := 6.0
	var count := 0
	var lit_color := Color("#F2B544")
	var edge_color := Color("#8CC4A8")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := SIZE / 2.0
		for k in PIPS:
			var c := Vector2(r + k * (SIZE + GAP), size.y / 2.0)
			if k < count:
				draw_circle(c, r, lit_color)
			else:
				draw_arc(c, r - 1.0, 0.0, TAU, 20, edge_color, 2.0, true)


## Three lines: the menu button's face. It says "Open menu" to a screen reader.
class MenuLines extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var c := size / 2.0
		for dy in [-6.0, 0.0, 6.0]:
			draw_line(c + Vector2(-9.0, dy), c + Vector2(9.0, dy), Color("#EEF6EF"), 2.5, true)


var host = null
var root: Control = null
var art: PeaksArt = null
var stock_btn: Button = null
var pile_btn: Button = null
var pips: PipStrip = null
var back_btn: Button = null  # takes the place of the pips when the way to win is lost
var snap := true
var cw := MIN_CARD
var ch := 62.0
var step := 37.0
var ox := 0.0
var top_y := 8.0
var row_dy := 40.0
var area_bottom := 300.0
var stock_pos := Vector2.ZERO
var pile_pos := Vector2.ZERO


func _init(h) -> void:
	host = h


func build_slots() -> void:
	root.clip_contents = true
	art = PeaksArt.new()
	root.add_child(art)
	stock_btn = Button.new()
	stock_btn.focus_mode = Control.FOCUS_ALL
	stock_btn.pressed.connect(host.tap_stock)
	root.add_child(stock_btn)
	pile_btn = Button.new()
	pile_btn.focus_mode = Control.FOCUS_NONE
	pile_btn.pressed.connect(func() -> void: pass)
	root.add_child(pile_btn)
	pips = PipStrip.new()
	root.add_child(pips)
	back_btn = Button.new()
	back_btn.name = "GoBackButton"
	back_btn.autowrap_mode = TextServer.AUTOWRAP_WORD
	back_btn.visible = false
	Look.dress(back_btn, {"normal": Look.key(host.AMBER, 14, host.AMBER_EDGE, 4),
		"hover": Look.key(host.AMBER.lightened(0.08), 14, host.AMBER_EDGE, 4),
		"pressed": Look.box(host.AMBER, 14, host.AMBER_EDGE, 1),
		"focus": Look.focus_ring(host.ON_FELT, 14), "ink": host.INK}, host.f_ui_bold, 18)
	back_btn.pressed.connect(host.go_back)
	root.add_child(back_btn)
	_dress_stock(false)
	_dress_pile()


func _dress_stock(lit: bool) -> void:
	var edge: Color = host.AMBER if lit else host.BACK_INK
	var w := 4 if lit else 1
	var normal := _bare(Look.box(host.BACK, 6, edge, w))
	Look.dress(stock_btn, {"normal": normal, "hover": _bare(Look.box(host.BACK.lightened(0.08), 6, edge, w)),
		"pressed": _bare(Look.box(host.BACK.lightened(0.16), 6, host.AMBER, 3)), "disabled": normal,
		"focus": Look.focus_ring(host.AMBER, 6), "ink": host.BACK_INK, "ink_disabled": host.BACK_INK}, host.f_num, 22)


## A card is narrow: its number needs the whole width with Larger text on.
func _bare(box: StyleBoxFlat) -> StyleBoxFlat:
	box.set_content_margin_all(2)
	return box


func _dress_pile() -> void:
	var st := Look.box(host.SLOT, 6, host.SLOT_EDGE, 1)
	Look.dress(pile_btn, {"normal": st, "hover": st, "pressed": st, "disabled": st,
		"focus": Look.focus_ring(host.AMBER, 6), "ink": host.SLOT_EDGE, "ink_disabled": host.SLOT_EDGE}, host.f_title, 22)


func snap_place() -> void:
	snap = true
	place_all()
	snap = false


func dims() -> void:
	var w: float = maxf(root.size.x, 300.0)
	var tw := minf(w, MAX_WIDTH)
	ox = (w - tw) / 2.0
	cw = clampf(floorf(tw * 0.13), MIN_CARD, 72.0)
	ch = floorf(cw * 1.4)
	step = (tw - cw) / 9.0
	stock_pos = Vector2(ox, root.size.y - ch - 4.0)
	area_bottom = stock_pos.y - 18.0
	var avail: float = area_bottom - 14.0
	row_dy = clampf((avail - ch) / 3.0 * 0.9, ch * 0.5, ch * 1.0)
	var tall := ch + 3.0 * row_dy
	top_y = 14.0 + maxf(0.0, (avail - tall) * 0.5)
	pile_pos = stock_pos + Vector2(cw + 14.0, 0.0)


func pos(i: int) -> Vector2:
	return Vector2(ox + R.X2[i] * 0.5 * step, top_y + R.ROW_OF[i] * row_dy)


## The minimum height the board needs: peaks at half-card row spacing plus the stock row.
func min_height() -> float:
	return ch * 3.5 + 40.0


func _geo(ctl: Control, p: Vector2, size: Vector2) -> void:
	ctl.position = p
	ctl.size = size
	ctl.custom_minimum_size = size


## One mountain behind each peak of cards, standing on the line under the bottom row.
func _peaks() -> Array:
	var out: Array = []
	var foot := top_y + 3.0 * row_dy + ch + 10.0
	var half := 1.5 * step + cw / 2.0
	for p in 3:
		var x := pos(p).x + cw / 2.0
		out.append([Vector2(x, top_y - 16.0), Vector2(x - half, foot), Vector2(x + half, foot)])
	return out


func place_all() -> void:
	if root == null or host.st.is_empty():
		return
	dims()
	root.custom_minimum_size.y = min_height()
	var st: Dictionary = host.st
	var hm: Dictionary = host.hint_move
	var hint_i := -1
	var hint_draw := false
	if not hm.is_empty():
		if hm["t"] == "play":
			hint_i = hm["i"]
		else:
			hint_draw = true
	art.position = Vector2.ZERO
	art.size = root.size
	art.peaks = _peaks()
	art.queue_redraw()
	# stock
	var n_stock: int = (st["stock"] as Array).size()
	_dress_stock(hint_draw)
	_geo(stock_btn, stock_pos, Vector2(cw, ch))
	stock_btn.text = str(n_stock)
	stock_btn.accessibility_name = I18n.t("Stock, %d cards left. Turn the next card.") % n_stock if n_stock > 0 else I18n.t("Stock, empty")
	stock_btn.z_index = 5
	# pile
	_geo(pile_btn, pile_pos, Vector2(cw, ch))
	pile_btn.accessibility_name = I18n.t("Pile card, %s") % host.card_name(R.top(st))
	pile_btn.z_index = 5
	# run pips
	var run := int(st["run"])
	var pw := PIP_COUNT * PIP_SIZE + (PIP_COUNT - 1) * PIP_GAP
	_geo(pips, Vector2(ox + minf(root.size.x, MAX_WIDTH) - pw, stock_pos.y + (ch - 24.0) / 2.0), Vector2(pw, 24.0))
	pips.count = mini(run, PIP_COUNT)
	pips.accessibility_name = I18n.t("Run of %d") % run
	pips.queue_redraw()
	# the way back
	var back: int = host.back_moves()
	pips.visible = back == 0
	back_btn.visible = back > 0
	if back > 0:
		var left := pile_pos.x + cw + 14.0
		var wide := ox + minf(root.size.x, MAX_WIDTH) - left
		back_btn.text = I18n.t("Go back 1 move") if back == 1 else I18n.t("Go back %d moves") % back
		back_btn.accessibility_name = back_btn.text
		var font := back_btn.get_theme_font("font")
		var words := font.get_multiline_string_size(back_btn.text, HORIZONTAL_ALIGNMENT_CENTER, wide - 28.0, back_btn.get_theme_font_size("font_size"))
		var tall := maxf(maxf(ch - 4.0, 52.0), words.y + 22.0)
		# Two lines with Larger text are taller than a card: the button then grows upwards.
		_geo(back_btn, Vector2(left, minf(stock_pos.y + (ch - tall) / 2.0, root.size.y - tall)), Vector2(wide, tall))
	# cards
	for c in 52:
		host.face(c).visible = false
	var tab: Array = st["tab"]
	for i in R.TAB:
		var c: int = tab[i]
		if c == -1:
			continue
		var f: CardFace = host.face(c)
		f.face_down = not R.exposed(st, i)
		_card(c, pos(i), 10 + i, i == hint_i, true)
	var waste: Array = st["waste"]
	if not waste.is_empty():
		var t: int = waste[waste.size() - 1]
		var f: CardFace = host.face(t)
		f.face_down = false
		if host.fly_card == t:
			f.position = stock_pos
			f.set_meta("placed", true)
		host.fly_card = -1
		_card(t, pile_pos, 45, false, false)


func _card(c: int, p: Vector2, z: int, lit: bool, interactive: bool) -> void:
	var f: CardFace = host.face(c)
	f.visible = true
	f.custom_minimum_size = Vector2(cw, ch)
	f.size = Vector2(cw, ch)
	f.z_index = z
	f.lifted = lit
	f.dimmed = false
	f.mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	f.focus_mode = Control.FOCUS_ALL if interactive else Control.FOCUS_NONE
	f.pivot_offset = Vector2(cw, ch) / 2.0
	_move(f, p)


func _move(f: CardFace, to: Vector2) -> void:
	var old: Variant = f.get_meta("mv") if f.has_meta("mv") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if snap or not f.has_meta("placed") or host.reduced_motion or host.instant or not host.is_inside_tree() or f.position.is_equal_approx(to):
		f.set_meta("placed", true)
		f.position = to
		return
	var tw: Tween = host.create_tween()
	f.set_meta("mv", tw)
	tw.tween_property(f, "position", to, GLIDE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
