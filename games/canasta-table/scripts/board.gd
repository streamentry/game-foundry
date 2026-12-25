extends RefCounted
## Canasta Table board, top to bottom: the computer's row and groups, the stock and the
## discard pile, your groups, your row, and your hand sorted by rank. Positions come
## from the board width, so the same code fits a phone, a tablet and a landscape window.
## The host owns all state; this only places cards and marks.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Card = preload("res://scripts/canasta_card.gd")
const Tile = preload("res://scripts/meld_tile.gd")
const MeldMark = preload("res://scripts/meld_mark.gd")
const Goals = preload("res://scripts/goal_strip.gd")

const GAP := 4.0
const GLIDE_S := 0.2
const MARK_H := 14.0
const ROW_PAD := 20.0
const TILE_GAP := 4.0
const ICON_W := 24.0

var host = null
var root: Control = null
var stock_card: Card = null
var discard_slot: Button = null
var table_panel: Panel = null
var opp_name: Label = null
var opp_score: Label = null
var opp_back: Card = null
var opp_count: Label = null
var opp_red: Control = null
var opp_red_count: Label = null
var you_name: Label = null
var you_score: Label = null
var you_red: Control = null
var you_red_count: Label = null
var chip: Control = null
var goals: Control = null
var opp_foot: Card = null
var stock_count: Label = null
var pile_count: Label = null
var snow: Control = null
var block: Control = null
var tiles: Array = []
var marks: Array = []
var snap := true
var spawn: Dictionary = {}  # card -> Vector2: where a newly shown card starts its glide
var cw := 50.0
var ch := 68.0
var row_pad := ROW_PAD
var per_row := 7
var layout_rows: Array = []


func _init(h) -> void:
	host = h


# ── build ───────────────────────────────────────────────────────────────────
func build() -> void:
	table_panel = Panel.new()
	table_panel.add_theme_stylebox_override("panel", Look.box(Color(host.FELT_DEEP, 0.45), 22, Color(host.BRASS, 0.34), 1))
	table_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(table_panel)
	opp_name = _name_label("Computer")
	opp_score = _num_label("Computer score")
	you_name = _name_label("You")
	you_score = _num_label("Your score")
	opp_back = Card.new()
	opp_back.setup("A", "S", host.look)
	opp_back.face_down = true
	opp_back.focus_mode = Control.FOCUS_NONE
	opp_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(opp_back)
	opp_count = _num_label("Computer cards in hand")
	opp_count.add_theme_color_override("font_color", host.ON_FELT)
	opp_red = _Red3.new(host)
	root.add_child(opp_red)
	opp_red_count = _num_label("Computer red 3s")
	you_red = _Red3.new(host)
	root.add_child(you_red)
	you_red_count = _num_label("Your red 3s")
	stock_card = Card.new()
	stock_card.setup("A", "S", host.look)
	stock_card.face_down = true
	stock_card.pressed.connect(host.tap_stock)
	root.add_child(stock_card)
	stock_count = _num_label("Cards in the stock")
	stock_count.add_theme_color_override("font_color", host.ON_FELT)
	discard_slot = Button.new()
	discard_slot.accessibility_name = "Discard pile, empty"
	discard_slot.focus_mode = Control.FOCUS_ALL
	discard_slot.pressed.connect(host.tap_discard)
	root.add_child(discard_slot)
	_dress_slot(false)
	pile_count = _num_label("Cards in the pile")
	pile_count.add_theme_color_override("font_color", host.ON_FELT)
	snow = _Snow.new(host)
	root.add_child(snow)
	block = _Block.new(host)
	root.add_child(block)
	chip = _OpenChip.new(host)
	root.add_child(chip)
	goals = Goals.new(host)
	root.add_child(goals)
	opp_foot = Card.new()
	opp_foot.setup("A", "S", host.look)
	opp_foot.face_down = true
	opp_foot.focus_mode = Control.FOCUS_NONE
	opp_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opp_foot.note_name = "Computer's foot, still face down"
	root.add_child(opp_foot)


func _name_label(text: String) -> Label:
	var l := Look.label(root, text, host.f_ui_bold, 18, host.ON_FELT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_FILL
	l.accessibility_name = text
	return l


func _num_label(a11y: String) -> Label:
	var l := Look.label(root, "0", host.f_num, 26, host.BRASS)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_FILL
	l.accessibility_name = a11y
	return l


func _dress_slot(lit: bool) -> void:
	var edge: Color = host.BRASS if lit else host.SLOT_EDGE
	var w := 3 if lit else 1
	var sb := Look.box(host.SLOT, 8, edge, w)
	Look.dress(discard_slot, {"normal": sb, "hover": Look.box(host.SLOT.lightened(0.08), 8, edge, w),
		"pressed": Look.box(host.SLOT.lightened(0.15), 8, host.BRASS, 2), "disabled": sb,
		"focus": Look.focus_ring(host.BRASS, 8), "ink": host.SLOT_EDGE, "ink_disabled": host.SLOT_EDGE})


# ── hand layout (pure: used by place_all and by tests) ──────────────────────
## Sort order for the hand: jokers, twos, then 4 to king and ace, then black 3s.
static func sort_key(c: int) -> int:
	if R.is_joker(c):
		return c - R.JOKER0 if c < R.DECK3 else c - R.JOKER_EXTRA + 4
	if R.is_wild(c):
		return 10 + R.suit(c) + (c / 52) * 4
	if R.is_black3(c):
		return 3000 + c
	var r := R.rank(c)
	return 100 + ((13 if r == 0 else r) * 200) + c


static func hand_rows(hand: Array, per: int) -> Dictionary:
	var sorted: Array = hand.duplicate()
	sorted.sort_custom(func(a: int, b: int) -> bool: return sort_key(a) < sort_key(b))
	var rows: Array = []
	for i in range(0, sorted.size(), per):
		rows.append(sorted.slice(i, i + per))
	if rows.is_empty():
		rows.append([])
	return {"rows": rows, "sorted": sorted}


## Meld display order: 4 up to king, ace last.
static func meld_order(side: Array) -> Array:
	var out: Array = side.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = 13 if int(a["rank"]) == 0 else int(a["rank"])
		var rb: int = 13 if int(b["rank"]) == 0 else int(b["rank"])
		return ra < rb)
	return out


# ── geometry ────────────────────────────────────────────────────────────────
func dims() -> void:
	var w: float = maxf(root.size.x, 300.0)
	per_row = clampi(int((w + GAP) / (58.0 + GAP)), 7, 14)
	cw = minf(floorf((w - GAP * (per_row - 1)) / per_row), 66.0)
	ch = floorf(cw * 1.36)


func snap_place() -> void:
	snap = true
	place_all()
	snap = false


func _tile_rows(n: int, w: float, tw: float) -> int:
	var per := maxi(int((w + TILE_GAP) / (tw + TILE_GAP)), 1)
	return maxi(ceili(float(n) / per), 1)


## Sizes for the rows: normal, or compact when the table would not fit the screen.
func _sizes(w: float, compact: bool) -> Dictionary:
	var tw := 48.0 if w < 420.0 else 56.0
	var otw := 36.0 if w < 420.0 else 44.0
	var h := cw * 1.36
	var pad := ROW_PAD
	var oh := 36.0
	var you_h := 36.0
	var gaps := 14.0
	if compact:
		tw = 44.0
		otw = 32.0
		h = cw * 1.26
		pad = 17.0
		oh = 32.0
		you_h = 32.0
		gaps = 8.0
	return {"tw": tw, "th": floorf(tw * (1.14 if compact else 1.2)), "otw": otw,
		"oth": floorf(otw * (1.2 if compact else 1.2)), "ch": floorf(h), "pad": pad, "oh": oh, "you_h": you_h, "gaps": gaps}


func _need(sz: Dictionary, o_rows: int, m_rows: int, hand_rows_n: int) -> float:
	var o_h: float = o_rows * (float(sz["oth"]) + TILE_GAP)
	var m_h: float = m_rows * (float(sz["th"]) + TILE_GAP)
	return float(sz["oh"]) + o_h + float(sz["ch"]) + 20.0 + m_h + float(sz["you_h"]) \
		+ hand_rows_n * (float(sz["ch"]) + float(sz["pad"])) + 3.0 * float(sz["gaps"])


func place_all() -> void:
	if root == null or host.st.is_empty():
		return
	dims()
	clear_tiles()
	var st: Dictionary = host.st
	var w: float = maxf(root.size.x, 300.0)
	var lay := hand_rows(st["hands"][0], per_row)
	var rows: Array = lay["rows"]
	var o_melds: Array = meld_order(st["melds"][1])
	var m_melds: Array = meld_order(st["melds"][0])
	var sz := _sizes(w, false)
	var fixed: float = host.page.get_combined_minimum_size().y - root.custom_minimum_size.y
	var avail: float = host.scroll.size.y - 16.0 - fixed
	var o_rows := _tile_rows(o_melds.size(), w, float(sz["otw"]))
	var m_rows := _tile_rows(m_melds.size(), w, float(sz["tw"]))
	if _need(sz, o_rows, m_rows, rows.size()) > avail:
		sz = _sizes(w, true)
		o_rows = _tile_rows(o_melds.size(), w, float(sz["otw"]))
		m_rows = _tile_rows(m_melds.size(), w, float(sz["tw"]))
	ch = float(sz["ch"])
	row_pad = float(sz["pad"])
	var tw: float = sz["tw"]
	var th: float = sz["th"]
	var otw: float = sz["otw"]
	var oth: float = sz["oth"]
	var oh: float = sz["oh"]
	var you_h: float = sz["you_h"]
	var gaps: float = sz["gaps"]
	var o_h: float = o_rows * (oth + TILE_GAP)
	var m_h: float = m_rows * (th + TILE_GAP)
	var hand_h: float = rows.size() * (ch + row_pad)
	var need: float = _need(sz, o_rows, m_rows, rows.size())
	var extra: float = clampf(root.size.y - need, 0.0, 240.0)
	var y_ot: float = oh + 2.0
	var y_pile: float = y_ot + o_h + gaps + extra * 0.3
	var y_mt: float = y_pile + ch + 20.0 + 2.0 + extra * 0.25
	var y_you: float = y_mt + m_h + gaps * 0.5 + extra * 0.3
	var y_hand: float = y_you + you_h + 6.0
	root.custom_minimum_size.y = need + 6.0
	_place_opponent(w, 0.0, st)
	_place_tiles(o_melds, 0.0, y_ot, w, otw, oth, false)
	table_panel.position = Vector2(0, y_pile - 10.0)
	table_panel.size = Vector2(w, ch + 20.0)
	_place_piles(w, y_pile, st)
	_place_tiles(m_melds, 0.0, y_mt, w, tw, th, true)
	_place_you(w, y_you, st)
	_place_hand(w, y_hand, lay)
	_clear_spawn()


func _place_opponent(w: float, y: float, st: Dictionary) -> void:
	_label_at(opp_name, Vector2(4, y + 3), "Computer", 100.0)
	_label_at(opp_score, Vector2(104, y + 2), str(host.scores[1]), 64.0)
	var n: int = (st["hands"][1] as Array).size()
	_geo(opp_back, Vector2(w - 34.0, y + 2.0), Vector2(24, 32))
	opp_back.visible = true
	var foot: bool = R.foot_waiting(st, 1)
	opp_foot.visible = foot
	_geo(opp_foot, Vector2(w - 66.0, y + 2.0), Vector2(24, 32))
	_label_at(opp_count, Vector2(w - (124.0 if foot else 92.0), y + 2.0), str(n), 54.0)
	opp_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var reds: int = (st["reds"][1] as Array).size()
	opp_red.visible = reds > 0
	opp_red_count.visible = reds > 0
	_geo(opp_red, Vector2(172.0, y + 3.0), Vector2(ICON_W, 30))
	_label_at(opp_red_count, Vector2(200.0, y + 2.0), str(reds), 40.0)
	host.opp_anchor = Vector2(w - 34.0, y + 2.0)


func _place_piles(w: float, y: float, st: Dictionary) -> void:
	var total: float = cw * 2.0 + 56.0
	var x_stock: float = (w - total) / 2.0
	var x_disc: float = x_stock + cw + 56.0
	var stock_n: int = (st["stock"] as Array).size()
	stock_card.visible = stock_n > 0
	_geo(stock_card, Vector2(x_stock, y), Vector2(cw, ch))
	stock_card.pivot_offset = Vector2(cw, ch) / 2.0
	stock_card.lifted = host.hint_pile == "stock"
	stock_card.accessibility_name = "Stock, %d cards. Tap to draw%s" % [stock_n, " two" if R.is_foot(st) else ""]
	_label_at(stock_count, Vector2(x_stock - 50.0, y + ch / 2.0 - 18.0), str(stock_n), 46.0)
	stock_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_geo(discard_slot, Vector2(x_disc, y), Vector2(cw, ch))
	var pile: Array = st["discard"]
	_dress_slot(host.hint_pile == "pile" and pile.is_empty())
	discard_slot.visible = true
	discard_slot.accessibility_name = "Discard pile, empty"
	_label_at(pile_count, Vector2(x_disc + cw + 8.0, y - 2.0), str(pile.size()), 46.0)
	pile_count.visible = not pile.is_empty()
	var top: int = pile.back() if not pile.is_empty() else -1
	var frozen: bool = top >= 0 and R.pile_frozen(st, 0)
	var blocked: bool = top >= 0 and (R.is_wild(top) or R.is_black3(top))
	snow.visible = frozen and not blocked if R.is_foot(st) else frozen
	block.visible = blocked
	_geo(snow, Vector2(x_disc + cw + 8.0, y + ch - 30.0), Vector2(30, 30))
	_geo(block, Vector2(x_disc + cw + 42.0, y + ch - 30.0), Vector2(30, 30))
	snow.accessibility_name = "Pile frozen: two natural cards needed" if frozen else ""
	block.accessibility_name = "Pile blocked by the top card" if blocked else ""
	if top >= 0:
		var f: Card = host.face(top)
		f.note_name = "Discard pile, top card %s, %d cards. Tap to take" % [R.name_of(top), pile.size()]
		if top == host.ai_threw:
			f.note_name += ", just thrown"
		f.queue_redraw()  # the card face takes its accessible name from note_name when it draws
		_card(top, Vector2(x_disc, y), 40, false, host.hint_pile == "pile")
	var shown := {}
	for c in st["hands"][0]:
		shown[c] = true
	if top >= 0:
		shown[top] = true
	for c in host.faces.keys():
		if not shown.has(c):
			var f2: Card = host.face(c)
			f2.visible = false
			if f2.has_meta("placed"):
				f2.remove_meta("placed")


func _place_tiles(melds: Array, x0: float, y0: float, w: float, tw: float, th: float, mine: bool) -> void:
	var per := maxi(int((w + TILE_GAP) / (tw + TILE_GAP)), 1)
	for i in melds.size():
		var m: Dictionary = melds[i]
		var t := Tile.new()
		var cards: Array = m["cards"]
		t.setup(int(m["rank"]), cards.size(), R.wild_count(cards), host.look, mine, R.is_foot(host.st))
		t.lit = mine and host.hint_rank == int(m["rank"])
		t.fresh = not mine and (host.ai_changed as Array).has(int(m["rank"]))
		var rowi: int = i / per
		var coli: int = i % per
		var count_in_row: int = mini(per, melds.size() - rowi * per)
		var row_w: float = count_in_row * tw + (count_in_row - 1) * TILE_GAP
		t.position = Vector2(x0 + (w - row_w) / 2.0 + coli * (tw + TILE_GAP), y0 + rowi * (th + TILE_GAP))
		t.size = Vector2(tw, th)
		t.custom_minimum_size = Vector2(tw, th)
		t.z_index = 4
		if mine:
			t.pressed.connect(host.tap_meld.bind(int(m["rank"])))
		root.add_child(t)
		tiles.append(t)


func _place_you(w: float, y: float, st: Dictionary) -> void:
	_label_at(you_name, Vector2(4, y + 5), "You", 52.0)
	_label_at(you_score, Vector2(56, y + 1), str(host.scores[0]), 72.0)
	var reds: int = (st["reds"][0] as Array).size()
	you_red.visible = reds > 0
	you_red_count.visible = reds > 0
	_geo(you_red, Vector2(132.0, y + 3.0), Vector2(ICON_W, 30))
	_label_at(you_red_count, Vector2(160.0, y + 1.0), str(reds), 40.0)
	var need: int = int(st["open_need"])
	var show_chip: bool = host.my_turn() and need > 0
	chip.visible = show_chip
	_geo(chip, Vector2(w - 124.0, y + 2.0), Vector2(120, 32))
	chip.set("laid", int(st["laid"]))
	chip.set("need", need)
	chip.accessibility_name = "Opening: %d of %d points laid" % [int(st["laid"]), need] if show_chip else ""
	chip.queue_redraw()
	goals.visible = R.is_foot(st) and not show_chip
	_geo(goals, Vector2(w - Goals.WIDTH - 4.0, y + 1.0), Vector2(Goals.WIDTH, 34))
	if goals.visible:
		goals.show_state(not R.foot_waiting(st, 0), R.has_clean(st, 0), R.has_dirty(st, 0))


func _place_hand(w: float, y0: float, lay: Dictionary) -> void:
	for m in marks:
		if is_instance_valid(m):
			(m as Node).queue_free()
	marks.clear()
	var rows: Array = lay["rows"]
	layout_rows = rows
	for ri in rows.size():
		var row: Array = rows[ri]
		var row_w: float = row.size() * cw + (row.size() - 1) * GAP
		var x0: float = (w - row_w) / 2.0
		var y: float = y0 + ri * (ch + row_pad)
		for i in row.size():
			var c: int = row[i]
			var lifted: bool = c in host.sel
			var lit: bool = c in host.hint_cards
			_card(c, Vector2(x0 + i * (cw + GAP), y), 10 + ri * 16 + i, lifted, lit)
			var f: Card = host.face(c)
			f.note_name = _card_name(c, lifted, lit)
		_row_marks(row, x0, y)


func _card_name(c: int, lifted: bool, lit: bool) -> String:
	var base := "Joker, wild" if R.is_joker(c) else R.name_of(c) + (", wild" if R.is_wild(c) else "")
	if R.is_black3(c):
		base += ", cannot be melded"
	return base + (", selected" if lifted else "") + (", hinted" if lit else "")


## A pill under each run of two or more same-rank natural cards in a row: three dots
## when three or more (can start a group), two dots for a pair.
func _row_marks(row: Array, x0: float, y: float) -> void:
	var i := 0
	while i < row.size():
		var c: int = row[i]
		if R.is_wild(c) or R.is_black3(c):
			i += 1
			continue
		var j := i
		while j + 1 < row.size() and not R.is_wild(row[j + 1]) and R.rank(row[j + 1]) == R.rank(c):
			j += 1
		var n := j - i + 1
		if n >= 2:
			var mark := MeldMark.new()
			var word: String = R.RANK_PLURAL[R.rank(c)]
			mark.setup("set" if n >= 3 else "pair", host.BRASS if n >= 3 else host.PALE, host.INK,
				"%d %s: %s" % [n, word, "enough for a group" if n >= 3 else "one more needed"])
			mark.position = Vector2(x0 + i * (cw + GAP) + 4.0, y + ch + 3.0)
			mark.size = Vector2((j - i) * (cw + GAP) + cw - 8.0, MARK_H)
			mark.z_index = 5
			root.add_child(mark)
			marks.append(mark)
		i = j + 1


# ── helpers ─────────────────────────────────────────────────────────────────
func _label_at(l: Label, pos: Vector2, text: String, width: float = 110.0) -> void:
	l.position = pos
	if l.text != text and text != "":
		l.text = text
	l.size = Vector2(width, 30.0)


func _geo(ctl: Control, pos: Vector2, size: Vector2) -> void:
	ctl.position = pos
	ctl.size = size
	ctl.custom_minimum_size = size


func _card(c: int, pos: Vector2, z: int, selected: bool, lit: bool) -> void:
	var f: Card = host.face(c)
	var was_shown := f.visible
	f.visible = true
	f.custom_minimum_size = Vector2(cw, ch)
	f.size = Vector2(cw, ch)
	f.z_index = z
	f.lifted = selected or lit
	f.dimmed = false
	f.pivot_offset = Vector2(cw, ch) / 2.0
	if not was_shown and spawn.has(c):
		f.position = spawn[c]
		f.set_meta("placed", true)
	_move(f, pos)


func _clear_spawn() -> void:
	spawn = {}


func clear_tiles() -> void:
	for t in tiles:
		if is_instance_valid(t):
			(t as Node).queue_free()
	tiles.clear()


func _move(f: Card, to: Vector2) -> void:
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


# ── drawn icons ─────────────────────────────────────────────────────────────
## A red 3: a small card with the number in red and a pip, so it reads without colour.
class _Red3 extends Control:
	var host = null

	func _init(h) -> void:
		host = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = host.CREAM
		sb.set_corner_radius_all(4)
		sb.border_color = host.CARD_RED
		sb.set_border_width_all(2)
		draw_style_box(sb, Rect2(Vector2(1, 1), size - Vector2(2, 2)))
		draw_string(host.f_num, Vector2(4, 20), "3", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, host.CARD_RED)
		draw_circle(Vector2(size.x - 7, size.y - 7), 3.2, host.CARD_RED)


## The frozen-pile mark: a six-armed snowflake.
class _Snow extends Control:
	var host = null

	func _init(h) -> void:
		host = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var rad := minf(size.x, size.y) / 2.0 - 2.0
		for k in 3:
			var a := PI * k / 3.0 + PI / 6.0
			var d := Vector2(cos(a), sin(a)) * rad
			draw_line(c - d, c + d, host.ON_FELT, 2.5, true)
		for k in 6:
			var a2 := PI * k / 3.0 + PI / 6.0
			var tip := c + Vector2(cos(a2), sin(a2)) * rad * 0.62
			var side := Vector2(-sin(a2), cos(a2)) * rad * 0.22
			var back := Vector2(cos(a2), sin(a2)) * rad * 0.28
			draw_line(tip, tip - back + side, host.ON_FELT, 2.0, true)
			draw_line(tip, tip - back - side, host.ON_FELT, 2.0, true)


## The blocked-pile mark: a circle with a bar across it.
class _Block extends Control:
	var host = null

	func _init(h) -> void:
		host = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var rad := minf(size.x, size.y) / 2.0 - 3.0
		draw_arc(c, rad, 0.0, TAU, 28, host.ON_FELT, 3.0, true)
		var d := Vector2(cos(PI / 4.0), -sin(PI / 4.0)) * rad
		draw_line(c - d, c + d, host.ON_FELT, 3.0, true)


## The opening gauge: a gate icon and "laid / needed", drawn so it is not a text label.
class _OpenChip extends Control:
	var host = null
	var laid := 0
	var need := 0

	func _init(h) -> void:
		host = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var done: bool = laid >= need
		var col: Color = host.BRASS
		draw_rect(Rect2(Vector2(3, 6), Vector2(3, 22)), host.ON_FELT)
		draw_rect(Rect2(Vector2(19, 6), Vector2(3, 22)), host.ON_FELT)
		draw_rect(Rect2(Vector2(3, 4), Vector2(19, 3)), host.ON_FELT)
		if done:
			draw_polyline(PackedVector2Array([Vector2(8, 18), Vector2(12, 23), Vector2(19, 11)]), col, 3.0, true)
		else:
			draw_rect(Rect2(Vector2(8, 24), Vector2(9, 3)), col)
		var f: Font = host.f_num
		var a := str(laid)
		draw_string(f, Vector2(30, 24), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
		var aw := f.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_line(Vector2(34 + aw, 27), Vector2(42 + aw, 8), host.ON_FELT, 2.0, true)
		draw_string(f, Vector2(48 + aw, 24), str(need), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, host.ON_FELT)
