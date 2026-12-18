extends RefCounted
## Pyramid Table board: a seven-row pyramid of overlapping cards, and below it the stock
## (face down), the waste, and three pips for the passes left. Positions come from the board
## width, so the same code fits a phone, a tablet and a landscape window. The host owns all state.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const PairMark = preload("res://scripts/pair_mark.gd")
const I18n = preload("res://scripts/i18n.gd")

const GAP := 4.0
const GLIDE_S := 0.2
const PIP := 18.0
const MIN_CW := 36.0
const MAX_CW := 56.0
const ROW_RATIO := 0.54  # least vertical pitch of a row, as a share of the card height
const ROW_RATIO_MAX := 0.8  # most, when the screen is tall: more of each covered card shows
const STOCK_DROP := 18.0  # space between the pyramid and the stock row

var host = null
var root: Control = null
var stock_slot: Button = null
var waste_slot: PanelContainer = null
var recycle_icon: Control = null
var pips: Array = []
var pip_box: Control = null
var count_label: Label = null
var rings: Array = []
var pair_marks: Dictionary = {}  # loc -> PairMark over each card that pairs with the selection
var snap := true
var cw := 48.0
var ch := 68.0
var ry := 36.0
var pad := 0.0  # extra space above the pyramid on a tall screen


func _init(h) -> void:
	host = h


func _plain(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func build_slots() -> void:
	stock_slot = Button.new()
	stock_slot.accessibility_name = I18n.t("Stock")
	stock_slot.focus_mode = Control.FOCUS_ALL
	stock_slot.pressed.connect(host.tap_stock)
	root.add_child(stock_slot)
	recycle_icon = Control.new()
	_plain(recycle_icon)
	recycle_icon.draw.connect(_draw_recycle)
	stock_slot.add_child(recycle_icon)
	waste_slot = PanelContainer.new()
	waste_slot.accessibility_name = I18n.t("Waste")
	_plain(waste_slot)
	root.add_child(waste_slot)
	pip_box = Control.new()
	_plain(pip_box)
	# The table is a physical layout: the pips sit right of the waste in every language.
	pip_box.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.add_child(pip_box)
	for _i in R.START_PASSES:
		var p := Panel.new()
		_plain(p)
		pip_box.add_child(p)
		pips.append(p)
	count_label = Look.label(root, "", host.f_num, 20, host.ON_FELT)
	count_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_plain(count_label)
	count_label.accessibility_name = I18n.t("Cards in stock")
	for _i in 2:
		var ring := Panel.new()
		_plain(ring)
		ring.add_theme_stylebox_override("panel", Look.box(Color(0, 0, 0, 0), 9, host.SAFFRON, 4))
		ring.z_index = 80
		ring.visible = false
		root.add_child(ring)
		rings.append(ring)
	_dress_slot(false)


func _dress_slot(lit: bool) -> void:
	var edge: Color = host.SAFFRON if lit else host.SLOT_EDGE
	var w := 4 if lit else 1
	var sb := Look.box(host.SLOT, 6, edge, w)
	Look.dress(stock_slot, {"normal": sb, "hover": Look.box(host.SLOT.lightened(0.08), 6, edge, w),
		"pressed": Look.box(host.SLOT.lightened(0.15), 6, host.SAFFRON, 2), "disabled": sb,
		"focus": Look.focus_ring(host.SAFFRON, 6), "ink": host.SLOT_EDGE, "ink_disabled": host.SLOT_EDGE}, host.f_title, 20)
	waste_slot.add_theme_stylebox_override("panel", Look.box(host.SLOT, 6, host.SLOT_EDGE, 1))


func snap_place() -> void:
	snap = true
	place_all()
	snap = false


func dims() -> void:
	var w: float = maxf(root.size.x, 300.0)
	cw = clampf(floorf((w - GAP * 6.0) / 7.0), MIN_CW, MAX_CW)
	ch = floorf(cw * 1.42)
	var spare: float = root.size.y - (STOCK_DROP + 2.0 * ch + 6.0)
	ry = clampf(floorf(spare / 6.0), floorf(ch * ROW_RATIO), floorf(ch * ROW_RATIO_MAX))
	pad = clampf(floorf((spare - 6.0 * ry) * 0.5), 0.0, 96.0)


## Left edge of the bottom row, which the stock and waste line up with.
func _left() -> float:
	var w: float = maxf(root.size.x, 300.0)
	return floorf((w - (7.0 * cw + 6.0 * GAP)) / 2.0)


func pyr_pos(idx: int) -> Vector2:
	var r := R.row_of(idx)
	var k := R.col_of(idx)
	var w: float = maxf(root.size.x, 300.0)
	var row_w := (r + 1) * cw + r * GAP
	return Vector2(floorf((w - row_w) / 2.0) + k * (cw + GAP), pad + r * ry)


func stock_y() -> float:
	return pad + 6.0 * ry + ch + STOCK_DROP


func stock_pos() -> Vector2:
	return Vector2(_left(), stock_y())


func waste_pos() -> Vector2:
	return Vector2(_left() + cw + GAP, stock_y())


func loc_pos(loc: int) -> Vector2:
	return waste_pos() if loc == R.WASTE else pyr_pos(loc)


func place_all() -> void:
	if root == null or host.st.is_empty():
		return
	dims()
	var st: Dictionary = host.st
	var hm: Dictionary = host.hint_move
	root.custom_minimum_size.y = stock_y() - pad + ch + 6.0 - (ry - floorf(ch * ROW_RATIO)) * 6.0
	var stock: Array = st["stock"]
	var waste: Array = st["waste"]
	# slots
	_geo(stock_slot, stock_pos(), Vector2(cw, ch))
	_dress_slot(not hm.is_empty() and hm["kind"] in ["draw", "recycle"])
	var can_cycle: bool = R.can_recycle(st)
	if not stock.is_empty():
		stock_slot.accessibility_name = I18n.t("Stock, %d cards") % stock.size()
	else:
		stock_slot.accessibility_name = I18n.t("Stock, empty. Turn the waste over") if can_cycle else I18n.t("Stock, empty")
	recycle_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	recycle_icon.visible = stock.is_empty() and can_cycle
	recycle_icon.queue_redraw()
	_geo(waste_slot, waste_pos(), Vector2(cw, ch))
	waste_slot.accessibility_name = I18n.t("Waste, empty") if waste.is_empty() else I18n.t("Waste, %s") % host.card_name(waste[waste.size() - 1])
	var px: float = _left() + 2.0 * (cw + GAP) + 12.0
	var py: float = stock_y() + (ch - (3.0 * PIP + 2.0 * 8.0)) / 2.0
	var passes: int = int(st["passes"])
	pip_box.size = Vector2(px + PIP, py + 3.0 * PIP + 16.0)
	pip_box.accessibility_name = I18n.t("Passes left: %d of %d") % [passes, R.START_PASSES]
	for i in pips.size():
		var p: Panel = pips[i]
		var on: bool = i < passes
		p.position = Vector2(px, py + i * (PIP + 8.0))
		p.size = Vector2(PIP, PIP)
		p.add_theme_stylebox_override("panel", Look.box(host.SAFFRON if on else Color(0, 0, 0, 0), 9, host.SAFFRON if on else host.SLOT_EDGE, 2))
	count_label.text = str(stock.size())
	count_label.size = Vector2(56, 28)
	count_label.position = Vector2(px + PIP + 12.0, stock_y() + (ch - 28.0) / 2.0)
	# cards: hide all, remember who was visible so a newly shown card snaps into place
	var was: Dictionary = {}
	for c in 52:
		var f: CardFace = host.face(c)
		was[c] = f.visible
		f.visible = false
		f.pairs = false
	var sel_card: int = host.selected_card()
	var lit: Array = []
	if not hm.is_empty() and hm["kind"] in ["pair", "king"]:
		lit.append(hm["a"])
		if hm["kind"] == "pair":
			lit.append(hm["b"])
	for i in R.PYR:
		var c: int = st["pyr"][i]
		if c != -1:
			_card(c, pyr_pos(i), 10 + R.row_of(i), c == sel_card, was[c], false)
	if not waste.is_empty():
		var wc: int = waste[waste.size() - 1]
		_card(wc, waste_pos(), 10, wc == sel_card, was[wc], false)
	if not stock.is_empty():
		var sc: int = stock[stock.size() - 1]
		_card(sc, stock_pos(), 10, false, was[sc], true)
	_pair_marks()
	# hint rings
	for i in rings.size():
		var ring: Panel = rings[i]
		ring.visible = false
		var pos := Vector2.ZERO
		if i < lit.size():
			pos = loc_pos(lit[i])
			ring.visible = true
		elif i == 0 and not hm.is_empty() and hm["kind"] in ["draw", "recycle"]:
			pos = stock_pos()
			ring.visible = true
		if ring.visible:
			ring.position = pos - Vector2(4, 4)
			ring.size = Vector2(cw + 8.0, ch + 8.0)


## One dashed mark over each free card that makes 13 with the selected card. Each marked card
## also says so to screen readers (its name ends ", pairs with it"); marks no longer needed are freed.
func _pair_marks() -> void:
	var want: Array = host.pair_locs()
	var marked: Array = []
	for loc in want:
		marked.append(R.card_at(host.st, loc))
	for loc in pair_marks.keys():
		if not want.has(loc):
			var old: Control = pair_marks[loc]
			pair_marks.erase(loc)
			old.remove_from_group("pair_mark")
			old.queue_free()
	for loc in want:
		var mk: Control = pair_marks.get(loc, null)
		if mk == null:
			mk = PairMark.new()
			root.add_child(mk)
			pair_marks[loc] = mk
			mk.show_mark(not host.reduced_motion and not host.instant)
		mk.position = loc_pos(loc)
		mk.size = Vector2(cw, ch)
		mk.z_index = 40
	for c in 52:
		host.face(c).pairs = marked.has(c)


func _geo(ctl: Control, pos: Vector2, size: Vector2) -> void:
	ctl.position = pos
	ctl.size = size
	ctl.custom_minimum_size = size


func _card(c: int, pos: Vector2, z: int, lifted: bool, was_visible: bool, down: bool) -> void:
	var f: CardFace = host.face(c)
	f.visible = true
	f.face_down = down
	f.custom_minimum_size = Vector2(cw, ch)
	f.size = Vector2(cw, ch)
	f.z_index = z
	f.lifted = lifted
	f.dimmed = false
	f.pivot_offset = Vector2(cw, ch) / 2.0
	_move(f, pos, not was_visible)


func _move(f: CardFace, to: Vector2, fresh: bool) -> void:
	var old: Variant = f.get_meta("mv") if f.has_meta("mv") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if fresh or snap or not f.has_meta("placed") or host.reduced_motion or host.instant or not host.is_inside_tree() or f.position.is_equal_approx(to):
		f.set_meta("placed", true)
		f.position = to
		return
	var tw: Tween = host.create_tween()
	f.set_meta("mv", tw)
	tw.tween_property(f, "position", to, GLIDE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Two arrows chasing round a circle: "turn the waste over for another pass".
func _draw_recycle() -> void:
	var c: Vector2 = recycle_icon.size / 2.0
	var r: float = minf(recycle_icon.size.x, recycle_icon.size.y) * 0.26
	var col: Color = host.SLOT_EDGE
	recycle_icon.draw_arc(c, r, deg_to_rad(200), deg_to_rad(340), 18, col, 3.0, true)
	recycle_icon.draw_arc(c, r, deg_to_rad(20), deg_to_rad(160), 18, col, 3.0, true)
	for a in [340.0, 160.0]:
		var p := c + Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a))) * r
		var t := Vector2(-sin(deg_to_rad(a)), cos(deg_to_rad(a)))
		var n := Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a)))
		recycle_icon.draw_colored_polygon(PackedVector2Array([p + t * 7.0, p - n * 6.0, p + n * 6.0]), col)
