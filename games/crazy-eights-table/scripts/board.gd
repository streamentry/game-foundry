extends RefCounted
## Crazy Eights Table board: the computer seats on top (a face-down card and a count,
## a star and a score), the stock, the discard pile and the current-suit badge in the
## middle, your hand below. Positions come from the board width, so the same code fits
## a phone, a tablet and a landscape window. The host owns all state; this only places
## cards and marks.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Glyph = preload("res://scripts/glyph.gd")

const GAP := 5.0
const GLIDE_S := 0.2
const ROW_PAD := 8.0
const SEAT_H := 80.0
const YOU_H := 46.0
const FAN_MAX := 8
const SUIT_ORDER := [3, 2, 0, 1]  # spades, hearts, clubs, diamonds: alternating colours

var host = null
var root: Control = null
var table_panel: Panel = null
var you_panel: Panel = null
var seat_panels: Array = []
var seat_backs: Array = []
var seat_names: Array = []
var seat_counts: Array = []
var seat_stars: Array = []
var seat_scores: Array = []
var you_name: Label = null
var you_star: Glyph = null
var you_score: Label = null
var stock_card: CardFace = null
var stock_count: Label = null
var pile_slot: Panel = null
var badge: Panel = null
var badge_glyph: Glyph = null
var dir_glyph: Glyph = null  # direction of play, shown when action cards are on with 3+ players
var snap := true
var spawn: Dictionary = {}  # card -> Vector2: where a newly shown card starts its glide
var cw := 60.0
var ch := 84.0
var per_row := 6
var layout_rows: Array = []


func _init(h) -> void:
	host = h


# ── build ───────────────────────────────────────────────────────────────────
func build() -> void:
	table_panel = Panel.new()
	table_panel.add_theme_stylebox_override("panel", Look.box(Color(host.FELT_DEEP, 0.38), 24, Color(host.AMBER, 0.32), 1))
	table_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(table_panel)
	you_panel = Panel.new()
	you_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(you_panel)
	for i in R.MAX_PLAYERS - 1:
		_build_seat()
	you_name = _name_label("You", "You")
	you_star = _star()
	you_score = _num_label("Your score", host.AMBER)
	stock_card = CardFace.new()
	stock_card.setup("A", "S", host.look)
	stock_card.face_down = true
	stock_card.pressed.connect(host.tap_stock)
	root.add_child(stock_card)
	stock_count = _num_label("Cards in the stock", host.ON_FELT)
	pile_slot = Panel.new()
	pile_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile_slot.add_theme_stylebox_override("panel", Look.box(host.SLOT, 8, host.SLOT_EDGE, 1))
	root.add_child(pile_slot)
	badge = Panel.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", Look.box(host.CREAM, 14, host.AMBER, 4, Color(0, 0, 0, 0.3), 6, Vector2(0, 3)))
	root.add_child(badge)
	badge_glyph = Glyph.new()
	badge_glyph.setup("S", host.INK)
	badge.add_child(badge_glyph)
	dir_glyph = Glyph.new()
	dir_glyph.name = "DirectionArrow"
	dir_glyph.setup("cw", host.ON_FELT)
	dir_glyph.add_to_group("board_icon")
	root.add_child(dir_glyph)


func _build_seat() -> void:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(p)
	seat_panels.append(p)
	var fan: Array = []
	for k in FAN_MAX:
		var back := CardFace.new()
		back.setup("A", "S", host.look)
		back.face_down = true
		back.focus_mode = Control.FOCUS_NONE
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(back)
		fan.append(back)
	seat_backs.append(fan)
	seat_names.append(_name_label("Computer", "Computer"))
	seat_counts.append(_num_label("Cards held", host.ON_FELT))
	seat_stars.append(_star())
	seat_scores.append(_num_label("Score", host.AMBER))


func _name_label(text: String, a11y: String) -> Label:
	var l := Look.label(root, text, host.f_ui_bold, 18, host.ON_FELT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_FILL
	l.accessibility_name = a11y
	return l


func _num_label(a11y: String, color: Color) -> Label:
	var l := Look.label(root, "0", host.f_num, 26, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_FILL
	l.accessibility_name = a11y
	return l


func _star() -> Glyph:
	var g := Glyph.new()
	g.setup("star", host.AMBER)
	root.add_child(g)
	return g


func _seat_style(active: bool) -> StyleBoxFlat:
	return Look.box(Color(host.FELT_DEEP, 0.38), 16, host.AMBER if active else Color(host.AMBER, 0.28), 4 if active else 1)


# ── hand layout (pure: used by place_all and by tests) ──────────────────────
## Your hand in table order: suits alternate black and red, ranks low to high.
static func sorted_hand(hand: Array) -> Array:
	var out: Array = hand.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool:
		var sa: int = SUIT_ORDER.find(R.suit(a))
		var sb: int = SUIT_ORDER.find(R.suit(b))
		return sa < sb or (sa == sb and R.rank(a) < R.rank(b)))
	return out


## Rows for `n` cards where one full row holds `cap`. Up to two rows never overlap;
## bigger hands use three or four rows whose cards overlap sideways.
static func row_count(n: int, cap: int) -> int:
	if n <= cap * 2:
		return maxi(1, ceili(float(n) / cap))
	return 3 if n <= cap * 4 else 4


static func hand_rows(hand: Array, cap: int) -> Array:
	var cards := sorted_hand(hand)
	var rows := row_count(cards.size(), cap)
	var per := ceili(float(cards.size()) / rows) if rows > 2 else cap
	var out: Array = []
	for i in range(0, cards.size(), maxi(per, 1)):
		out.append(cards.slice(i, i + per))
	if out.is_empty():
		out.append([])
	return out


# ── geometry ────────────────────────────────────────────────────────────────
func dims() -> void:
	var w: float = maxf(root.size.x, 300.0)
	per_row = 11 if w >= 760.0 else 6
	cw = minf(floorf((w - GAP * (per_row - 1)) / per_row), 70.0 if per_row == 6 else 64.0)
	ch = floorf(cw * 1.4)


func snap_place() -> void:
	snap = true
	place_all()
	snap = false


func place_all() -> void:
	if root == null or host.st.is_empty():
		return
	dims()
	var st: Dictionary = host.st
	var w: float = maxf(root.size.x, 300.0)
	var rows := hand_rows(st["hands"][0], per_row)
	var tall: bool = rows.size() > 2
	var row_step: float = ch * 0.58 if tall else ch + ROW_PAD
	var hand_h: float = row_step * (rows.size() - 1) + ch
	var need: float = SEAT_H + 10.0 + ch + 24.0 + 10.0 + YOU_H + hand_h + 6.0
	var extra: float = clampf(root.size.y - need, 0.0, 300.0)
	var pile_extra: float = minf(extra * 0.6, ch * 0.7)
	var pch: float = floorf(ch + pile_extra)
	var pcw: float = minf(floorf(pch / 1.4), floorf((w - 80.0) / 3.0))
	pch = floorf(pcw * 1.4)
	var spare: float = maxf(extra - (pch - ch), 0.0)
	var y_pile: float = SEAT_H + 22.0 + spare * 0.5
	var y_you: float = y_pile + pch + 22.0 + spare * 0.5
	var y_hand: float = y_you + YOU_H
	root.custom_minimum_size.y = y_hand + hand_h + 4.0
	_place_seats(w, st)
	table_panel.position = Vector2(0, y_pile - 12.0)
	table_panel.size = Vector2(w, pch + 24.0)
	_place_table(w, y_pile, st, pcw, pch)
	_place_you(w, y_you, st)
	_place_hand(w, y_hand, rows, row_step, st)
	_clear_spawn()


func _place_seats(w: float, st: Dictionary) -> void:
	var n_opp: int = int(st["players"]) - 1
	var seat_w: float = (w - 6.0 * (n_opp - 1)) / n_opp
	var small: bool = seat_w < 160.0
	var obw := 26.0
	var obh := 36.0
	var fan_max: int = 4 if small else 6
	var step: float = 8.0 if small else 12.0
	host.opp_anchors = []
	for i in seat_panels.size():
		var shown: bool = i < n_opp
		for ctl in [seat_panels[i], seat_names[i], seat_counts[i], seat_stars[i], seat_scores[i]]:
			(ctl as Control).visible = shown
		var fan: Array = seat_backs[i]
		var cards: int = (st["hands"][i + 1] as Array).size() if shown else 0
		var k: int = mini(cards, fan_max)
		var x: float = i * (seat_w + 6.0)
		for j in fan.size():
			var back: CardFace = fan[j]
			back.visible = shown and j < k
			if back.visible:
				_geo(back, Vector2(x + 12 + step * j, 36), Vector2(obw, obh))
				back.z_index = 1 + j
		if not shown:
			continue
		var who: int = i + 1
		var p: Panel = seat_panels[i]
		p.position = Vector2(x, 0)
		p.size = Vector2(seat_w, SEAT_H)
		p.add_theme_stylebox_override("panel", _seat_style(st["phase"] != "over" and int(st["turn"]) == who))
		p.accessibility_name = "%s, %d cards, score %d" % [host.pname(who), cards, int(host.scores[who])]
		var nm: Label = seat_names[i]
		nm.text = host.pname(who)
		nm.accessibility_name = host.pname(who)
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_label_at(nm, Vector2(x + 10, 6), Vector2(seat_w - 20.0 - 52.0, 28))
		var star: Glyph = seat_stars[i]
		_geo(star, Vector2(x + seat_w - 58.0, 11), Vector2(16, 16))
		var sc: Label = seat_scores[i]
		sc.text = str(host.scores[who])
		sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_label_at(sc, Vector2(x + seat_w - 38.0, 5), Vector2(34, 30))
		sc.add_theme_font_size_override("font_size", 20)
		var ct: Label = seat_counts[i]
		ct.text = str(cards)
		ct.accessibility_name = "%d cards" % cards
		var ct_x: float = x + 12 + obw + step * maxi(k - 1, 0) + 10
		_label_at(ct, Vector2(ct_x, 38), Vector2(minf(56.0, x + seat_w - ct_x - 4.0), 34))
		if k > 0:
			host.opp_anchors.append((fan[0] as Control).position)
		else:
			host.opp_anchors.append(Vector2(x + 12, 36))


func _place_table(w: float, y: float, st: Dictionary, pcw: float, pch: float) -> void:
	var bd: float = minf(pcw, pch * 0.78)
	var total: float = 44.0 + pcw * 2.0 + bd + 28.0
	var x0: float = (w - total) / 2.0
	var x_stock: float = x0 + 44.0
	var x_disc: float = x_stock + pcw + 14.0
	var x_badge: float = x_disc + pcw + 14.0
	var stock_n: int = (st["stock"] as Array).size()
	var must_draw: bool = host.my_turn() and R.must_draw(st, 0)
	var may_draw: bool = host.my_turn() and R.can_draw(st, 0)
	stock_card.visible = stock_n > 0 or may_draw  # empty but refillable: it is still the way to draw
	_geo(stock_card, Vector2(x_stock, y), Vector2(pcw, pch))
	stock_card.pivot_offset = Vector2(pcw, pch) / 2.0
	stock_card.lifted = must_draw or host.hint_kind == "stock"
	stock_card.badge = "Try" if host.hint_kind == "stock" else ""
	stock_card.accessibility_name = "Stock, %d cards. Tap to draw" % stock_n if may_draw else "Stock, %d cards" % stock_n
	_label_at(stock_count, Vector2(x0, y + pch / 2.0 - 18.0), Vector2(40, 36))
	stock_count.text = str(stock_n)
	stock_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pile_slot.position = Vector2(x_disc, y)
	pile_slot.size = Vector2(pcw, pch)
	var top: int = R.top(st)
	for c in 52:
		var f: CardFace = host.face(c)
		if c != top and not _in_hand(st, c):
			f.visible = false
			if f.has_meta("placed"):
				f.remove_meta("placed")
	var tf: CardFace = host.face(top)
	tf.accessibility_name = "Discard pile, top card %s" % R.name_of(top)
	tf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tf.focus_mode = Control.FOCUS_NONE
	tf.badge = ""
	_card(top, Vector2(x_disc, y), 40, false, false, false, Vector2(pcw, pch))
	_geo(badge, Vector2(x_badge, y + (pch - bd) / 2.0), Vector2(bd, bd))
	var s: int = int(st["suit"])
	badge.accessibility_name = "Current suit: %s" % R.SUIT_WORD[s]
	var gs: float = bd * 0.6
	badge_glyph.setup(R.SUITS[s], host.suit_ink(s))
	badge_glyph.position = Vector2((bd - gs) / 2.0, (bd - gs) / 2.0)
	badge_glyph.size = Vector2(gs, gs)
	var turns: bool = st.get("actions", false) == true and int(st["players"]) > 2
	dir_glyph.visible = turns
	if turns:
		dir_glyph.setup("cw" if int(st.get("dir", 1)) > 0 else "ccw", host.ON_FELT)
		# Under the stock count, left of the stock: always inside the table, at any width.
		var ds := 26.0
		_geo(dir_glyph, Vector2(x0 + 40.0 - ds - 2.0, maxf(y + pch / 2.0 + 20.0, y + pch - ds)), Vector2(ds, ds))


func _in_hand(st: Dictionary, c: int) -> bool:
	return c in st["hands"][0]


func _place_you(w: float, y: float, st: Dictionary) -> void:
	var mine: bool = host.my_turn() or (st["phase"] == "suit" and int(st["turn"]) == 0)
	you_panel.position = Vector2(0, y)
	you_panel.size = Vector2(w, YOU_H - 4.0)
	you_panel.add_theme_stylebox_override("panel", _seat_style(mine))
	you_panel.accessibility_name = "You, %d cards, score %d" % [(st["hands"][0] as Array).size(), int(host.scores[0])]
	_label_at(you_name, Vector2(12, y + 7), Vector2(60, 28))
	_geo(you_star, Vector2(70, y + 13), Vector2(16, 16))
	_label_at(you_score, Vector2(92, y + 3), Vector2(70, 34))
	you_score.text = str(host.scores[0])
	you_score.add_theme_font_size_override("font_size", 22)


func _place_hand(w: float, y0: float, rows: Array, row_step: float, st: Dictionary) -> void:
	var shown := {}
	layout_rows = rows
	var playing: bool = host.my_turn()
	var legal: Array = R.legal_plays(st, 0) if playing else []
	for ri in rows.size():
		var row: Array = rows[ri]
		var step: float = cw + GAP
		var row_w: float = row.size() * cw + (row.size() - 1) * GAP
		if row_w > w and row.size() > 1:
			step = (w - cw) / (row.size() - 1)
			row_w = w
		else:
			row_w = (row.size() - 1) * step + cw
		var x0: float = (w - row_w) / 2.0
		var y: float = y0 + ri * row_step
		for i in row.size():
			var c: int = row[i]
			shown[c] = true
			var lit: bool = c in legal
			var f: CardFace = host.face(c)
			f.mouse_filter = Control.MOUSE_FILTER_STOP
			f.focus_mode = Control.FOCUS_ALL
			f.badge = "Try" if (c == host.hint_card and lit) else ""
			_card(c, Vector2(x0 + i * step, y), 10 + ri * 14 + i, lit, false, playing and not lit)
			f.accessibility_name = _card_name(c, playing, lit)
	for c in st["hands"][0]:
		if not shown.has(c):
			host.face(c).visible = false


func _card_name(c: int, playing: bool, lit: bool) -> String:
	var base := R.name_of(c)
	if R.is_eight(c):
		base += ", wild"
	if playing:
		base += ", playable" if lit else ", not playable"
	return base


# ── helpers ─────────────────────────────────────────────────────────────────
func _label_at(l: Control, pos: Vector2, size: Vector2) -> void:
	l.custom_minimum_size = Vector2.ZERO
	l.position = pos
	l.size = size


func _geo(ctl: Control, pos: Vector2, size: Vector2) -> void:
	ctl.custom_minimum_size = size
	ctl.position = pos
	ctl.size = size


func _card(c: int, pos: Vector2, z: int, lifted: bool, _lit: bool, dimmed: bool, dims: Vector2 = Vector2.ZERO) -> void:
	var f: CardFace = host.face(c)
	var was_shown := f.visible
	var d: Vector2 = dims if dims != Vector2.ZERO else Vector2(cw, ch)
	f.visible = true
	f.custom_minimum_size = d
	f.size = d
	f.z_index = z
	f.lifted = lifted
	f.dimmed = dimmed
	f.pivot_offset = d / 2.0
	if not was_shown and spawn.has(c):
		f.position = spawn[c]
		f.set_meta("placed", true)
	_move(f, pos)


func _clear_spawn() -> void:
	spawn = {}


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
