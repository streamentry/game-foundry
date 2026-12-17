extends RefCounted
## Dominoes Table board: the computer's face-down tiles on top, the chain on the table
## panel, the boneyard and your pip total, then your tiles. Positions come from the
## board size, so the same code fits a phone, a tablet and a landscape window.
## The host owns all state; this only places tiles and marks.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Tile = preload("res://scripts/domino_tile.gd")
const Slot = preload("res://scripts/end_slot.gd")
const I18n = preload("res://scripts/i18n.gd")

const GAP := 6.0
const GLIDE_S := 0.2
const OPP_H := 56.0
const MID_H := 58.0
const LIFT_PAD := 26.0
const CHAIN_MIN := 120.0
const SLOT_TOUCH := 48.0

var host = null
var root: Control = null
var table_panel: Panel = null
var opp_name: Label = null
var opp_score: Label = null
var you_name: Label = null
var you_score: Label = null
var yard: _Boneyard = null
var yard_count: Label = null
var chip: Control = null
var chip_label: Label = null
var ghost: _Ghost = null
var slot_l: Slot = null
var slot_r: Slot = null
var backs: Array = []
var tiles: Dictionary = {}
var snap := true
var spawn: Dictionary = {}  # tile -> Vector2: where a newly shown tile starts its glide
var opp_anchor := Vector2.ZERO
var yard_anchor := Vector2.ZERO
var hand_w := 52.0
var hand_h := 91.0
var chain_s := 36.0
var hand_rows := 1
var per_row := 7


func _init(h) -> void:
	host = h


# ── build ───────────────────────────────────────────────────────────────────
func build() -> void:
	table_panel = Panel.new()
	table_panel.add_theme_stylebox_override("panel", Look.box(Color(host.TABLE_DEEP, 0.45), 24, Color(host.GOLD, 0.32), 1))
	table_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(table_panel)
	ghost = _Ghost.new(host)
	root.add_child(ghost)
	opp_name = _name_label(I18n.t("Computer"))
	opp_score = _num_label(I18n.t("Computer score"))
	you_name = _name_label(I18n.t("You"))
	you_score = _num_label(I18n.t("Your score"))
	for i in 22:
		var b := Tile.new()
		b.setup(host.look)
		b.face_down = true
		b.make_inert()
		b.accessibility_name = I18n.t("Computer tile")
		root.add_child(b)
		backs.append(b)
	slot_l = _slot("l")
	slot_r = _slot("r")
	yard = _Boneyard.new(host)
	yard.pressed.connect(host.tap_boneyard)
	root.add_child(yard)
	yard_count = _num_label(I18n.t("Tiles in the boneyard"))
	chip = Control.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(chip)
	chip.add_child(_PipIcon.new(host))
	chip_label = Look.label(chip, "0", host.f_num, 28, host.ON_TABLE)
	chip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	chip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip_label.size_flags_horizontal = Control.SIZE_FILL


func _slot(side: String) -> Slot:
	var s := Slot.new()
	s.setup(host.look)
	s.side = side
	s.pressed.connect(host.tap_end.bind(side))
	root.add_child(s)
	return s


func _name_label(text: String) -> Label:
	var l := Look.label(root, text, host.f_ui_bold, 18, host.ON_TABLE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.accessibility_name = text
	return l


func _num_label(a11y: String) -> Label:
	var l := Look.label(root, "0", host.f_num, 28, host.GOLD_TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.accessibility_name = a11y
	return l


func tile(t: int) -> Tile:
	if tiles.has(t):
		return tiles[t]
	var d := Tile.new()
	d.setup(host.look, R.high(t), R.low(t))
	d.pressed.connect(host.tap_tile.bind(t))
	root.add_child(d)
	tiles[t] = d
	return d


# ── chain flow (pure: used by place_all and by tests) ───────────────────────
## Lays `n_tiles` tiles plus two end slots in reading order (like text, wrapping at the
## board width). Returns {"s", "pos": [Vector2], "w": block width, "h": block height}.
## Item 0 is the left slot, items 1..n are the tiles, item n+1 the right slot.
static func flow(n_tiles: int, avail_w: float, avail_h: float) -> Dictionary:
	var best: Dictionary = {}
	for s in range(40, 19, -1):
		best = _flow_at(n_tiles, float(s), avail_w)
		if best["h"] <= avail_h:
			break
	return best


static func _flow_at(n_tiles: int, s: float, avail_w: float) -> Dictionary:
	var g := maxf(3.0, roundf(s * 0.12))
	var row_gap := 16.0
	var widths: Array = [s]
	for i in n_tiles:
		widths.append(2.0 * s)
	widths.append(s)
	var pos: Array = []
	var x := 0.0
	var row := 0
	var row_w: Array = [0.0]
	for i in widths.size():
		var w: float = widths[i]
		if x > 0.0 and x + w > avail_w:
			row_w[row] = x - g
			row += 1
			row_w.append(0.0)
			x = 0.0
		pos.append(Vector2(x, row * (s + row_gap)))
		x += w + g
	row_w[row] = x - g
	var block_w := 0.0
	for rw in row_w:
		block_w = maxf(block_w, rw)
	return {"s": s, "pos": pos, "w": block_w, "h": (row + 1) * s + row * row_gap, "rows": row + 1}


# ── geometry ────────────────────────────────────────────────────────────────
func snap_place() -> void:
	snap = true
	place_all()
	snap = false


func place_all() -> void:
	if root == null or host.st.is_empty():
		return
	var st: Dictionary = host.st
	var w: float = maxf(root.size.x, 300.0)
	var h: float = root.size.y
	var hand: Array = (st["hands"][0] as Array).duplicate()
	hand.sort()
	per_row = 14 if w >= 760.0 else 7
	hand_w = minf(56.0, floorf((w - GAP * (per_row - 1)) / per_row))
	hand_h = floorf(hand_w * 1.75)
	hand_rows = maxi(1, ceili(float(hand.size()) / per_row))
	var hand_block: float = LIFT_PAD + hand_rows * hand_h + (hand_rows - 1) * GAP + 8.0
	var y_chain: float = OPP_H + 6.0
	var chain_h: float = maxf(CHAIN_MIN, h - y_chain - MID_H - hand_block - 12.0)
	root.custom_minimum_size.y = y_chain + CHAIN_MIN + MID_H + hand_block + 12.0
	var y_mid: float = y_chain + chain_h + 6.0
	var y_hand: float = y_mid + MID_H + 2.0
	_place_opponent(w, 0.0, st)
	table_panel.position = Vector2(0, y_chain)
	table_panel.size = Vector2(w, chain_h)
	_place_chain(w, y_chain, chain_h, st)
	_place_mid(w, y_mid, st)
	_place_hand(w, y_hand, hand, st)
	_hide_unused(st)
	spawn = {}


## Width of a label's text at its current font and size (Larger text included).
func _text_w(l: Label) -> float:
	var f := l.get_theme_font("font")
	return f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 2.0


func _label_at(l: Label, pos: Vector2, size: Vector2, text: String = "") -> void:
	l.position = pos
	l.size = size
	if text != "":
		l.text = text


func _place_opponent(w: float, y: float, st: Dictionary) -> void:
	var small: bool = root.size.y < 560.0 and w < 420.0
	# Names are measured, so a longer word in another language pushes the score along
	# instead of running under it.
	var name_w := maxf(_text_w(opp_name), 40.0)
	_label_at(opp_name, Vector2(4, y), Vector2(name_w, OPP_H))
	_label_at(opp_score, Vector2(4.0 + name_w + 6.0, y), Vector2(66, OPP_H), str(host.scores[1]))
	var n: int = (st["hands"][1] as Array).size()
	var bw := 22.0 if small else 26.0
	var bh := 38.0 if small else 46.0
	var x_start := maxf(200.0, opp_score.position.x + _text_w(opp_score) + 8.0)
	var avail: float = w - x_start - 2.0
	var step: float = minf(bw * 0.7, (avail - bw) / maxf(float(n - 1), 1.0))
	var x0: float = w - (bw + step * maxf(n - 1.0, 0.0)) - 2.0
	for i in backs.size():
		var b: Tile = backs[i]
		b.visible = i < n
		if i < n:
			b.custom_minimum_size = Vector2(bw, bh)
			b.size = Vector2(bw, bh)
			b.position = Vector2(x0 + step * i, y + (OPP_H - bh) / 2.0)
			b.z_index = 1 + i
	opp_anchor = Vector2(x0 + step * maxf(n - 1.0, 0.0) * 0.5, y + (OPP_H - bh) / 2.0)


func _place_chain(w: float, y: float, area_h: float, st: Dictionary) -> void:
	var chain: Array = st["chain"]
	var empty := chain.is_empty()
	ghost.visible = empty
	slot_l.visible = not empty
	slot_r.visible = not empty
	if empty:
		var gs := clampf(area_h * 0.12, 34.0, 56.0)
		ghost.size = Vector2(gs * 2.0, gs)
		ghost.position = Vector2((w - gs * 2.0) / 2.0, y + (area_h - gs) / 2.0)
		ghost.queue_redraw()
		return
	var pad := 10.0
	var lay := flow(chain.size(), w - 2.0 * pad, area_h - 2.0 * pad)
	chain_s = lay["s"]
	var s: float = chain_s
	var x0: float = (w - float(lay["w"])) / 2.0
	var y0: float = y + (area_h - float(lay["h"])) / 2.0
	var pos: Array = lay["pos"]
	var e := R.ends(st)
	var e_l: int = e["l"]
	var e_r: int = e["r"]
	var sel_places: Array = host.selected_places()
	_place_slot(slot_l, Vector2(x0, y0) + pos[0], s, e_l, "l" in sel_places, w)
	_place_slot(slot_r, Vector2(x0, y0) + pos[chain.size() + 1], s, e_r, "r" in sel_places, w)
	for i in chain.size():
		var link: Dictionary = chain[i]
		var t: int = link["t"]
		var d: Tile = tile(t)
		var was_shown := d.visible
		d.visible = true
		d.vertical = false
		d.set_pips(link["l"], link["r"])
		d.make_inert()
		d.lit = false
		d.chosen = false
		d.hinted = false
		d.dimmed = false
		d.last = t == host.last_t
		d.custom_minimum_size = Vector2(2.0 * s, s)
		d.size = Vector2(2.0 * s, s)
		d.pivot_offset = d.size / 2.0
		d.z_index = 2
		d.accessibility_name = I18n.t("Chain tile %s") % R.spoken(t)
		if not was_shown and spawn.has(t):
			d.position = spawn[t]
			d.set_meta("placed", true)
		_move(d, Vector2(x0, y0) + pos[i + 1])


func _place_slot(sl: Slot, at: Vector2, s: float, value: int, lit: bool, w: float) -> void:
	sl.vis = s
	sl.value = value
	sl.lit = lit
	var node := Vector2(maxf(s, SLOT_TOUCH), maxf(s, SLOT_TOUCH))
	sl.custom_minimum_size = node
	sl.size = node
	var p := at + Vector2(s, s) / 2.0 - node / 2.0
	sl.position = Vector2(clampf(p.x, 0.0, w - node.x), p.y)
	sl.z_index = 6 if lit else 1
	var word: String = I18n.t(R.WORDS[value])
	if sl.side == "l":
		sl.accessibility_name = I18n.t("Left end, %s. Tap to play the chosen tile here") % word if lit else I18n.t("Left end, %s") % word
	else:
		sl.accessibility_name = I18n.t("Right end, %s. Tap to play the chosen tile here") % word if lit else I18n.t("Right end, %s") % word
	sl.queue_redraw()


func _place_mid(w: float, y: float, st: Dictionary) -> void:
	var draw_mode: bool = st["mode"] == "draw"
	var n_yard: int = (st["boneyard"] as Array).size()
	yard.visible = draw_mode
	yard_count.visible = draw_mode
	var x_you := 4.0
	if draw_mode:
		yard.size = Vector2(66, 54)
		yard.custom_minimum_size = yard.size
		yard.position = Vector2(0, y + 2.0)
		yard.count = n_yard
		yard.lit = host.can_draw_now()
		yard.hinted = host.hint_kind == "draw"
		yard.accessibility_name = I18n.t("Boneyard, %d tiles. Tap to draw one") % n_yard if n_yard > 0 else I18n.t("Boneyard, empty")
		yard_anchor = yard.position + Vector2(10, 8)
		_label_at(yard_count, Vector2(70, y), Vector2(40, MID_H), str(n_yard))
		x_you = 114.0
	var you_w := maxf(_text_w(you_name), 40.0)
	_label_at(you_name, Vector2(x_you, y), Vector2(you_w, MID_H))
	_label_at(you_score, Vector2(x_you + you_w + 6.0, y), Vector2(72, MID_H), str(host.scores[0]))
	var total: int = R.hand_pips(st["hands"][0])
	chip_label.text = str(total)
	chip.accessibility_name = I18n.t("Pips in your hand: %d") % total
	chip.size = Vector2(98, MID_H)
	chip.position = Vector2(w - 100.0, y)
	chip.get_child(0).position = Vector2(0, (MID_H - 22.0) / 2.0)
	chip_label.position = Vector2(46, 0)
	chip_label.size = Vector2(52, MID_H)


func _place_hand(w: float, y0: float, hand: Array, st: Dictionary) -> void:
	var my_turn: bool = host.my_turn()
	var playable: Array = R.playable_tiles(st, 0) if my_turn else []
	for i in hand.size():
		var t: int = hand[i]
		var ri: int = i / per_row
		var in_row: int = mini(per_row, hand.size() - ri * per_row)
		var ci: int = i % per_row
		var row_w: float = in_row * hand_w + (in_row - 1) * GAP
		var x: float = (w - row_w) / 2.0 + ci * (hand_w + GAP)
		var y: float = y0 + LIFT_PAD + ri * (hand_h + GAP)
		var d: Tile = tile(t)
		var was_shown := d.visible
		d.visible = true
		d.vertical = true
		d.set_pips(R.high(t), R.low(t))
		d.mouse_filter = Control.MOUSE_FILTER_STOP
		d.focus_mode = Control.FOCUS_ALL
		d.last = false
		d.custom_minimum_size = Vector2(hand_w, hand_h)
		d.size = Vector2(hand_w, hand_h)
		d.pivot_offset = d.size / 2.0
		d.z_index = 10 + ci
		var ok: bool = t in playable
		d.lit = ok
		d.chosen = t == host.sel
		d.hinted = t == host.hint_tile
		d.dimmed = my_turn and not playable.is_empty() and not ok
		var word: String = R.spoken(t)
		if d.chosen:
			d.accessibility_name = I18n.t("%s, chosen") % word
		elif ok:
			d.accessibility_name = I18n.t("%s, can play") % word
		elif my_turn:
			d.accessibility_name = I18n.t("%s, no match") % word
		else:
			d.accessibility_name = word
		if not was_shown and spawn.has(t):
			d.position = spawn[t]
			d.set_meta("placed", true)
		_move(d, Vector2(x, y))


func _hide_unused(st: Dictionary) -> void:
	var shown := {}
	for t in st["hands"][0]:
		shown[t] = true
	for link in st["chain"]:
		shown[link["t"]] = true
	for t in tiles:
		if not shown.has(t):
			var d: Tile = tiles[t]
			d.visible = false
			if d.has_meta("placed"):
				d.remove_meta("placed")


func _move(d: Control, to: Vector2) -> void:
	var old: Variant = d.get_meta("mv") if d.has_meta("mv") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if snap or not d.has_meta("placed") or host.reduced_motion or host.instant or not host.is_inside_tree() or d.position.is_equal_approx(to):
		d.set_meta("placed", true)
		d.position = to
		return
	var tw: Tween = host.create_tween()
	d.set_meta("mv", tw)
	tw.tween_property(d, "position", to, GLIDE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## The boneyard: a stack of face-down tiles. Raised with a gold edge when drawing is
## what you must do; dashed outline when empty.
class _Boneyard extends Button:
	var host = null
	var count := 0:
		set(v):
			count = v
			queue_redraw()
	var lit := false:
		set(v):
			lit = v
			queue_redraw()
	var hinted := false:
		set(v):
			hinted = v
			queue_redraw()

	func _init(h) -> void:
		host = h
		text = ""
		flat = true
		var none := StyleBoxEmpty.new()
		for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(k, none)

	func _draw() -> void:
		var gold: Color = host.GOLD
		var raise := -6.0 if (lit or hinted) else 0.0
		if count <= 0:
			var col := Color(host.ON_TABLE, 0.55)
			var r := Rect2(Vector2(8, 16), Vector2(42, 22))
			for seg in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end],
					[r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
				draw_dashed_line(seg[0], seg[1], col, 2.0, 6.0, true, true)
			return
		var layers := mini(3, count)
		for i in layers:
			var k := layers - 1 - i
			var r2 := Rect2(Vector2(4 + k * 8, 26 - k * 12 + raise), Vector2(42, 22))
			var edge: Color = gold if (lit or hinted) else Color(0, 0, 0, 0.4)
			Tile.paint(self, r2, 0, 0, false, true, host.look, edge, 3 if (lit or hinted) else 1)
		if hinted:
			var tri := PackedVector2Array([Vector2(24, -14), Vector2(42, -14), Vector2(33, -3)])
			draw_colored_polygon(tri, gold)
		if has_focus():
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.border_color = host.ON_TABLE
			ring.set_border_width_all(3)
			ring.set_corner_radius_all(10)
			ring.expand_margin_left = 2.0
			ring.expand_margin_right = 2.0
			ring.expand_margin_top = 2.0
			ring.expand_margin_bottom = 2.0
			draw_style_box(ring, Rect2(Vector2.ZERO, size))

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
			queue_redraw()


## A tile with pips as the pip-total icon.
class _PipIcon extends Control:
	var host = null

	func _init(h) -> void:
		host = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(40, 22)
		size = Vector2(40, 22)

	func _draw() -> void:
		Tile.paint(self, Rect2(Vector2(2, 1), Vector2(36, 18)), 3, 2, false, false, host.look, Color(0, 0, 0, 0.4), 1)


## A faint, dashed tile outline marking where the first tile goes.
class _Ghost extends Control:
	var host = null

	func _init(h) -> void:
		host = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var col := Color(host.ON_TABLE, 0.5)
		var r := Rect2(Vector2.ZERO, size)
		for seg in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end],
				[r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
			draw_dashed_line(seg[0], seg[1], col, 2.0, 7.0, true, true)
		draw_line(Vector2(size.x / 2.0, 4), Vector2(size.x / 2.0, size.y - 4), col, 2.0, true)
