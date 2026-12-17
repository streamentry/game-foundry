extends RefCounted
## Gin Rummy Table board: the computer's face-down hand on top, the stock and the
## discard pile in the middle, your hand below in meld groups. Positions come from
## the board width, so the same code fits a phone, a tablet and a landscape window.
## The host owns all state; this only places cards and marks.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const MeldMark = preload("res://scripts/meld_mark.gd")

const GAP := 5.0
const GLIDE_S := 0.2
const MARK_H := 18.0
const ROW_PAD := 30.0

var host = null
var root: Control = null
var stock_card: CardFace = null
var discard_slot: Button = null
var backs: Array = []
var marks: Array = []
var table_panel: Panel = null
var opp_name: Label = null
var opp_score: Label = null
var you_name: Label = null
var you_score: Label = null
var dw_chip: Control = null
var dw_icon: _DeadwoodIcon = null
var dw_label: Label = null
var stock_count: Label = null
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
	var tp := Look.box(Color(host.FELT_DEEP, 0.38), 24, Color(host.BRASS, 0.32), 1)
	table_panel.add_theme_stylebox_override("panel", tp)
	table_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(table_panel)
	opp_name = _name_label("Computer")
	opp_score = _num_label("Computer score")
	you_name = _name_label("You")
	you_score = _num_label("Your score")
	stock_card = CardFace.new()
	stock_card.setup("A", "S", host.look)
	stock_card.face_down = true
	stock_card.pressed.connect(host.tap_stock)
	root.add_child(stock_card)
	stock_count = _num_label("Cards in the stock")
	discard_slot = Button.new()
	discard_slot.accessibility_name = "Discard pile, empty"
	discard_slot.focus_mode = Control.FOCUS_ALL
	discard_slot.pressed.connect(host.tap_discard)
	root.add_child(discard_slot)
	_dress_slot(false)
	for i in R.HAND + 1:
		var b := CardFace.new()
		b.setup("A", "S", host.look)
		b.face_down = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.accessibility_name = "Computer card"
		root.add_child(b)
		backs.append(b)
	dw_chip = Control.new()
	dw_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dw_chip)
	dw_icon = _DeadwoodIcon.new(host)
	dw_chip.add_child(dw_icon)
	dw_label = Look.label(dw_chip, "0", host.f_num, 28, host.ON_FELT)
	dw_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	dw_label.size_flags_horizontal = Control.SIZE_FILL


func _name_label(text: String) -> Label:
	var l := Look.label(root, text, host.f_ui_bold, 18, host.ON_FELT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_FILL
	l.accessibility_name = text
	return l


func _num_label(a11y: String) -> Label:
	var l := Look.label(root, "0", host.f_num, 28, host.BRASS)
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
## Rows of {card, group} for your hand: groups first, never split across rows if
## two rows are enough, then the deadwood from low to high. group is an index into
## `groups` (each {kind, cards}) or -1 for deadwood.
static func hand_rows(hand: Array, per: int) -> Dictionary:
	var best := R.best(hand)
	var groups: Array = []
	for m in best["melds"]:
		var cards: Array = (m["cards"] as Array).duplicate()
		cards.sort_custom(func(a: int, b: int) -> bool:
			return R.rank(a) < R.rank(b) or (R.rank(a) == R.rank(b) and a < b))
		groups.append({"kind": m["kind"], "cards": cards})
	groups.sort_custom(func(a, b) -> bool:
		if a["kind"] != b["kind"]:
			return a["kind"] == "run"
		return int(a["cards"][0]) < int(b["cards"][0]))
	var dead: Array = (best["dead"] as Array).duplicate()
	dead.sort_custom(func(a: int, b: int) -> bool:
		return R.rank(a) < R.rank(b) or (R.rank(a) == R.rank(b) and a < b))
	var rows: Array = [[]]
	for gi in groups.size():
		var g: Array = groups[gi]["cards"]
		if not (rows.back() as Array).is_empty() and (rows.back() as Array).size() + g.size() > per:
			rows.append([])
		for c in g:
			(rows.back() as Array).append({"card": c, "group": gi})
	for c in dead:
		var placed := false
		for row in rows:
			if (row as Array).size() < per:
				row.append({"card": c, "group": -1})
				placed = true
				break
		if not placed:
			rows.append([{"card": c, "group": -1}])
	if rows.size() > 2 and per < R.HAND + 1:
		var flat: Array = []
		for row in rows:
			flat.append_array(row)
		rows = []
		for i in range(0, flat.size(), per):
			rows.append(flat.slice(i, i + per))
	return {"rows": rows, "groups": groups, "dead": dead, "points": best["points"]}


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
	var hand: Array = st["hands"][0]
	var lay := hand_rows(hand, per_row)
	var rows: Array = lay["rows"]
	var small: bool = root.size.y < 560.0 and w < 420.0
	var oh := 46.0 if small else 54.0
	var obw := 30.0 if small else 36.0
	var obh := 42.0 if small else 50.0
	var you_h := 40.0
	var hand_h: float = rows.size() * (ch + ROW_PAD)
	var need: float = oh + ch + you_h + hand_h + 3.0 * 10.0
	var extra: float = clampf(root.size.y - need, 0.0, 320.0)
	var y_opp := 0.0
	var y_pile: float = oh + 10.0 + extra * 0.3
	var y_you: float = y_pile + ch + 10.0 + extra * 0.7
	var y_hand: float = y_you + you_h + 2.0
	root.custom_minimum_size.y = y_hand + hand_h + 4.0
	_place_opponent(w, y_opp, oh, obw, obh, st)
	table_panel.position = Vector2(0, y_pile - 12.0)
	table_panel.size = Vector2(w, ch + 24.0)
	_place_piles(w, y_pile, st)
	_place_you(w, y_you, lay)
	_place_hand(w, y_hand, lay)
	_clear_spawn()


func _place_opponent(w: float, y: float, oh: float, obw: float, obh: float, st: Dictionary) -> void:
	_label_at(opp_name, Vector2(4, y + 2), "Computer")
	_label_at(opp_score, Vector2(4, y + 22), str(host.scores[1]))
	opp_score.add_theme_color_override("font_color", host.BRASS)
	var n: int = (st["hands"][1] as Array).size()
	var name_w := 118.0
	var avail: float = w - name_w - 4.0
	var step: float = minf(obw * 0.72, (avail - obw) / maxf(float(n - 1), 1.0))
	var x0: float = w - (obw + step * (n - 1)) - 2.0
	for i in backs.size():
		var b: CardFace = backs[i]
		b.visible = i < n
		if i < n:
			b.custom_minimum_size = Vector2(obw, obh)
			b.size = Vector2(obw, obh)
			b.position = Vector2(x0 + step * i, y + (oh - obh) / 2.0)
			b.z_index = 1 + i
	host.opp_anchor = Vector2(x0 + step * maxf(n - 1.0, 0.0) * 0.5, y + (oh - obh) / 2.0)


func _place_piles(w: float, y: float, st: Dictionary) -> void:
	var total: float = cw * 2.0 + 36.0
	var x_stock: float = (w - total) / 2.0
	var x_disc: float = x_stock + cw + 36.0
	var stock_n: int = (st["stock"] as Array).size()
	stock_card.visible = stock_n > 0
	_geo(stock_card, Vector2(x_stock, y), Vector2(cw, ch))
	stock_card.pivot_offset = Vector2(cw, ch) / 2.0
	stock_card.lifted = host.hint_pile == "stock"
	stock_card.accessibility_name = "Stock, %d cards. Tap to draw" % stock_n
	_label_at(stock_count, Vector2(x_stock - 42.0, y + ch / 2.0 - 18.0), str(stock_n))
	stock_count.size = Vector2(40, 36)
	stock_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_geo(discard_slot, Vector2(x_disc, y), Vector2(cw, ch))
	_dress_slot(host.hint_pile == "discard" and (st["discard"] as Array).is_empty())
	discard_slot.visible = true
	var pile: Array = st["discard"]
	if pile.is_empty():
		discard_slot.accessibility_name = "Discard pile, empty"
	var top: int = pile.back() if not pile.is_empty() else -1
	for c in 52:
		var f: CardFace = host.face(c)
		if c != top:
			f.visible = false
			if f.has_meta("placed") and not _in_hand(st, c):
				f.remove_meta("placed")
	if top >= 0:
		var f: CardFace = host.face(top)
		f.accessibility_name = "Discard pile, top card %s. Tap to take" % R.name_of(top)
		_card(top, Vector2(x_disc, y), 40, false, host.hint_pile == "discard")


func _in_hand(st: Dictionary, c: int) -> bool:
	return c in st["hands"][0]


func _place_you(w: float, y: float, lay: Dictionary) -> void:
	_label_at(you_name, Vector2(4, y + 6), "You")
	you_name.size = Vector2(70, 30)
	_label_at(you_score, Vector2(58, y + 1), str(host.scores[0]))
	you_score.size = Vector2(70, 36)
	var dw: int = host.shown_deadwood()
	dw_label.text = str(dw)
	var kn: int = host.knock_ready()
	var cue: bool = kn >= 0 if host.sel < 0 else (kn >= 0 and dw <= R.KNOCK_MAX)
	if dw_icon.knock_cue != cue:
		dw_icon.knock_cue = cue
		dw_icon.queue_redraw()
	dw_chip.accessibility_name = "Deadwood %d" % dw
	if cue:
		dw_chip.accessibility_name += ", you can go gin" if dw == 0 else ", you can knock"
	dw_chip.size = Vector2(110, 36)
	dw_chip.position = Vector2(w - 112.0, y + 1)
	dw_icon.position = Vector2(0, 4)
	dw_icon.size = Vector2(30, 28)
	dw_label.position = Vector2(38, 0)
	dw_label.size = Vector2(70, 36)


func _place_hand(w: float, y0: float, lay: Dictionary) -> void:
	for m in marks:
		if is_instance_valid(m):
			(m as Node).queue_free()
	marks.clear()
	var st: Dictionary = host.st
	var rows: Array = lay["rows"]
	var shown := {}
	layout_rows = rows
	for ri in rows.size():
		var row: Array = rows[ri]
		var row_w: float = row.size() * cw + (row.size() - 1) * GAP
		var x0: float = (w - row_w) / 2.0
		var y: float = y0 + ri * (ch + ROW_PAD)
		for i in row.size():
			var c: int = row[i]["card"]
			shown[c] = true
			var lifted: bool = c == host.sel
			var lit: bool = c == host.hint_card
			_card(c, Vector2(x0 + i * (cw + GAP), y), 10 + ri * 12 + i, lifted, lit)
			(host.face(c) as CardFace).accessibility_name = _card_name(c, row[i]["group"], lay, lifted)
		_row_marks(row, x0, y, lay)
	for c in st["hands"][0]:
		if not shown.has(c):
			host.face(c).visible = false


func _card_name(c: int, gi: int, lay: Dictionary, lifted: bool) -> String:
	var base := R.name_of(c)
	if gi >= 0:
		base += ", in a %s" % lay["groups"][gi]["kind"]
	else:
		base += ", deadwood"
	return base + (", selected" if lifted else "")


func _row_marks(row: Array, x0: float, y: float, lay: Dictionary) -> void:
	var i := 0
	while i < row.size():
		var gi: int = row[i]["group"]
		if gi < 0:
			i += 1
			continue
		var j := i
		while j + 1 < row.size() and row[j + 1]["group"] == gi:
			j += 1
		var g: Dictionary = lay["groups"][gi]
		var mark := MeldMark.new()
		var is_run: bool = g["kind"] == "run"
		var names: Array = []
		for c in g["cards"]:
			names.append(R.short_of(c))
		mark.setup(g["kind"], host.BRASS if is_run else host.SAGE, host.INK,
			"%s: %s" % ["Run" if is_run else "Set", " ".join(names)])
		mark.position = Vector2(x0 + i * (cw + GAP) + 4.0, y + ch + 6.0)
		mark.size = Vector2((j - i) * (cw + GAP) + cw - 8.0, MARK_H)
		mark.z_index = 5
		root.add_child(mark)
		marks.append(mark)
		i = j + 1


# ── helpers ─────────────────────────────────────────────────────────────────
func _label_at(l: Label, pos: Vector2, text: String) -> void:
	l.position = pos
	if l.text != text and text != "":
		l.text = text
	l.size = Vector2(max(l.custom_minimum_size.x, 110.0), 30.0)


func _geo(ctl: Control, pos: Vector2, size: Vector2) -> void:
	ctl.position = pos
	ctl.size = size
	ctl.custom_minimum_size = size


func _card(c: int, pos: Vector2, z: int, selected: bool, lit: bool) -> void:
	var f: CardFace = host.face(c)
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


## The deadwood icon: a card with a slash through it, drawn, with no text.
class _DeadwoodIcon extends Control:
	var host = null
	## A brass frame around the icon: a discard here lets you knock. Static, no motion.
	var knock_cue := false

	func _init(h) -> void:
		host = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var card := Rect2(Vector2(5, 1), Vector2(20, 26))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = host.ON_FELT
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		draw_style_box(sb, card)
		draw_line(Vector2(2, 26), Vector2(28, 2), host.BRASS, 3.0, true)
		if knock_cue:
			var frame := StyleBoxFlat.new()
			frame.draw_center = false
			frame.border_color = host.BRASS
			frame.set_border_width_all(2)
			frame.set_corner_radius_all(7)
			draw_style_box(frame, Rect2(Vector2(-3, -4), Vector2(36, 36)))
