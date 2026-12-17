extends RefCounted
## FreeCell Table board: four free cells and four foundations across the top, eight
## columns below. Positions come from the board width, so the same code fits a phone,
## a tablet and a landscape window. The host owns all state.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const TargetCard = preload("res://scripts/target_card.gd")
const TargetMark = preload("res://scripts/target_mark.gd")
const I18n = preload("res://scripts/i18n.gd")
const MARK_ON_CARD := Color("#0E5566")

const GAP := 4.0
const GLIDE_S := 0.2
const MARK_Z := 80  # above every card on the table, below the sheets
const CAN_TAKE := ", can take it"
const SUIT_GLYPH := ["♣", "♦", "♥", "♠"]
const SUIT_WORD := ["Clubs", "Diamonds", "Hearts", "Spades"]

var host = null
var root: Control = null
var cell_slots: Array = []
var found_slots: Array = []
var col_slots: Array = []
var snap := true
var cw := 44.0
var ch := 62.0
var col_off := 15.0  # vertical step between the cards of a column, from the last place_all
var marks: Array = []  # pool of destination marks, reused; hidden when unused


func _init(h) -> void:
	host = h


func _slot(a11y: String, glyph: String, cb: Callable) -> Button:
	var b := Button.new()
	b.accessibility_name = a11y
	b.text = glyph
	b.flat = false
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cb)
	root.add_child(b)
	return b


func _dress(b: Button, lit: bool) -> void:
	var edge: Color = host.CORAL if lit else host.SLOT_EDGE
	var w := 3 if lit else 1
	var st := Look.box(host.SLOT, 6, edge, w)
	Look.dress(b, {"normal": st, "hover": Look.box(host.SLOT.lightened(0.08), 6, edge, w), "pressed": Look.box(host.SLOT.lightened(0.15), 6, host.CORAL, 2),
		"disabled": st, "focus": Look.focus_ring(host.CORAL, 6), "ink": host.SLOT_EDGE, "ink_disabled": host.SLOT_EDGE}, host.f_title, 26)


func build_slots() -> void:
	for k in R.CELLS:
		var b := _slot(I18n.t("Free cell %d, empty") % (k + 1), "", host.tap_slot.bind("cell", k))
		cell_slots.append(b)
		_dress(b, false)
	for s in 4:
		var b := _slot(I18n.t("%s foundation, empty") % I18n.t(SUIT_WORD[s]), SUIT_GLYPH[s], host.tap_slot.bind("found", s))
		found_slots.append(b)
		_dress(b, false)
	for i in R.COLS:
		var b := _slot(I18n.t("Empty column %d") % (i + 1), "", host.tap_slot.bind("col", i))
		col_slots.append(b)
		_dress(b, false)


func snap_place() -> void:
	snap = true
	place_all()
	snap = false


func dims() -> void:
	var w: float = maxf(root.size.x, 300.0)
	cw = floorf((w - GAP * 7.0) / 8.0)
	ch = floorf(cw * 1.42)


func slot_pos(i: int) -> Vector2:
	return Vector2(i * (cw + GAP), 0.0)


func col_origin(i: int) -> Vector2:
	return Vector2(i * (cw + GAP), ch + 14.0)


func place_all() -> void:
	if root == null or host.st.is_empty():
		return
	dims()
	var st: Dictionary = host.st
	var sel_cards: Array = host.selected_cards()
	var hm: Dictionary = host.hint_move
	var tg: Array = host.targets()
	var takes := {}
	for t in tg:
		takes["%s:%d" % [t["to"], t["j"]]] = true
	var max_len := 7
	for col in st["cols"]:
		max_len = maxi(max_len, (col as Array).size())
	var avail: float = maxf(root.size.y - (ch + 14.0) - ch, 60.0)
	var off: float = clampf(avail / float(maxi(max_len - 1, 1)), 15.0, ch * 0.56)
	col_off = off
	root.custom_minimum_size.y = ch + 14.0 + ch + off * 12.0
	var lit_cell := -1
	var lit_col := -1
	var lit_found := false
	if not hm.is_empty():
		match hm["to"]:
			"cell":
				lit_cell = hm["j"]
			"col":
				lit_col = hm["j"]
			"found":
				lit_found = true
	for k in R.CELLS:
		var b: Button = cell_slots[k]
		_geo(b, slot_pos(k), Vector2(cw, ch))
		_dress(b, k == lit_cell)
		var cell := I18n.t("Free cell %d, empty") % (k + 1) if st["cells"][k] == -1 else I18n.t("Free cell %d, %s") % [k + 1, host.card_name(st["cells"][k])]
		b.accessibility_name = cell + _suffix(takes, "cell:%d" % k)
	for s in 4:
		var b: Button = found_slots[s]
		_geo(b, slot_pos(R.CELLS + s), Vector2(cw, ch))
		_dress(b, lit_found and not hm.is_empty() and R.suit(_hint_card(hm)) == s)
		var n: int = st["found"][s]
		var fname := I18n.t("%s foundation, empty") % I18n.t(SUIT_WORD[s]) if n == 0 else I18n.t("%s foundation, %d cards") % [I18n.t(SUIT_WORD[s]), n]
		b.accessibility_name = fname + _suffix(takes, "found:%d" % s)
		b.text = SUIT_GLYPH[s] if n == 0 else ""
	for i in R.COLS:
		var b: Button = col_slots[i]
		var col: Array = st["cols"][i]
		_geo(b, col_origin(i), Vector2(cw, ch))
		_dress(b, i == lit_col and col.is_empty())
		b.visible = col.is_empty()
		b.accessibility_name = (I18n.t("Empty column %d") % (i + 1)) + _suffix(takes, "col:%d" % i)
	var order := 10
	for c in range(52):
		var f: CardFace = host.face(c)
		f.visible = false
		_take(c, false)
	for k in R.CELLS:
		var c: int = st["cells"][k]
		if c != -1:
			_card(c, slot_pos(k), order, c in sel_cards, c == _hint_card(hm) and not hm.is_empty())
	for s in 4:
		var n: int = st["found"][s]
		for r in n:
			var c: int = s * 13 + r
			var f: CardFace = host.face(c)
			_card(c, slot_pos(R.CELLS + s), order + r, false, false)
			f.visible = r == n - 1
	var dest_top := -1
	if not hm.is_empty() and hm["to"] == "col":
		var dc: Array = st["cols"][hm["j"]]
		if not dc.is_empty():
			dest_top = dc[dc.size() - 1]
	for i in R.COLS:
		var col: Array = st["cols"][i]
		for idx in col.size():
			var c: int = col[idx]
			_card(c, col_origin(i) + Vector2(0, idx * off), order + idx, c in sel_cards, _in_hint(c, hm, i, idx, col.size()) or c == dest_top)
	for j in R.COLS:
		var col: Array = st["cols"][j]
		if takes.has("col:%d" % j) and not col.is_empty():
			_take(col[col.size() - 1], true)
	_place_marks(tg)


func _suffix(takes: Dictionary, key: String) -> String:
	return I18n.t(CAN_TAKE) if takes.has(key) else ""


func _take(c: int, on: bool) -> void:
	(host.face(c) as TargetCard).can_take = on


## One mark per destination: a free cell or foundation slot, or the top card of a column
## (the slot itself when the column is empty). Marks are reused and the spare ones hidden.
func _place_marks(tg: Array) -> void:
	var rects: Array = []
	var on_card: Array = []  # a mark over an ivory card is drawn in deep teal, so it reads (8:1)
	for t in tg:
		var j: int = t["j"]
		match t["to"]:
			"cell":
				rects.append(Rect2(slot_pos(j), Vector2(cw, ch)))
			"found":
				rects.append(Rect2(slot_pos(R.CELLS + j), Vector2(cw, ch)))
			_:
				var n: int = (host.st["cols"][j] as Array).size()
				rects.append(Rect2(col_origin(j) + Vector2(0, maxi(n - 1, 0) * col_off), Vector2(cw, ch)))
				on_card.append(rects.size() - 1 if n > 0 else -1)
	while marks.size() < rects.size():
		var mk := TargetMark.new()
		mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mk.z_index = MARK_Z
		mk.color = host.SLOT_EDGE
		root.add_child(mk)
		marks.append(mk)
	for k in marks.size():
		var mk: TargetMark = marks[k]
		mk.visible = k < rects.size()
		if mk.visible:
			var r: Rect2 = rects[k]
			_geo(mk, r.position, r.size)
			mk.color = MARK_ON_CARD if on_card.has(k) else host.SLOT_EDGE
			mk.queue_redraw()


func _hint_card(m: Dictionary) -> int:
	if m.is_empty():
		return -1
	var st: Dictionary = host.st
	if m["from"] == "cell":
		return st["cells"][m["i"]]
	var col: Array = st["cols"][m["i"]]
	return col[col.size() - int(m["n"])]


func _in_hint(c: int, hm: Dictionary, col_i: int, idx: int, size: int) -> bool:
	if hm.is_empty() or hm["from"] != "col" or hm["i"] != col_i:
		return false
	return idx >= size - int(hm["n"])


func _geo(ctl: Control, pos: Vector2, size: Vector2) -> void:
	ctl.position = pos
	ctl.size = size
	ctl.custom_minimum_size = size


func _card(c: int, pos: Vector2, z: int, lifted: bool, lit: bool) -> void:
	var f: CardFace = host.face(c)
	f.visible = true
	f.custom_minimum_size = Vector2(cw, ch)
	f.size = Vector2(cw, ch)
	f.z_index = z
	f.lifted = lifted or lit
	f.dimmed = false
	f.pivot_offset = Vector2(cw, ch) / 2.0
	_move(f, pos - (Vector2(0, 6) if lifted else Vector2.ZERO))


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
