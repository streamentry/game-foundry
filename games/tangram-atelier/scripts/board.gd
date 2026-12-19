## Silhouette card and piece tray. Owns the figure-to-pixel mapping and the seven piece views.
## It shows state it is given; it never decides rules.
extends Control

signal piece_grabbed(index: int)
signal piece_released(index: int, centre: Vector2)
signal piece_tapped(index: int)

const Rules = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const PieceView = preload("res://scripts/piece_view.gd")
const Look = preload("res://scripts/kit/skin.gd")

## Tray pieces are drawn smaller than on the card so two rows fit a phone width.
const TRAY_SCALE := 0.42
const GAP := 10.0
const MARGIN := 0.08
## Width kept free for the page scrollbar, so the layout never depends on the board's own live size.
const SCROLL_RESERVE := 14.0
const PAGE_SIDE := 32.0

var figure: Dictionary = {}
var views: Array = []
var last: Dictionary = {}
var reduced := false
var card := 300.0
## Left edge of the card: the card is a square centred in the width when the height budget makes it narrower.
var card_x := 0.0
## Most height the card and tray may take so the whole play screen fits without scrolling (set by main).
var height_budget := INF
## The card never shrinks below this share of the width; below it the page scrolls instead.
const MIN_CARD_SHARE := 0.62
## Width of the layout and full extent (card plus tray) in pixels; fixed by the canvas, not by the scroll container.
var width := 300.0
var extent := Vector2(300.0, 300.0)
var unit := 60.0
var tray_unit := 25.0
var origin := Vector2.ZERO
var fig_min := Vector2.ZERO
var fig_span := Vector2.ONE
var home: Array = []
var hint_slot := -1
var guides := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	# The board is a physical layout: the card and tray stay put in every language, right-to-left included.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	get_viewport().size_changed.connect(_fit)


## Show `fig`. The seven piece views are created once and reused, so changing figures never frees nodes.
func load_figure(fig: Dictionary) -> void:
	figure = fig
	last = {}
	hint_slot = -1
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for sp in fig["pieces"]:
		for v in Rules.vertices(sp):
			lo = lo.min(v)
			hi = hi.max(v)
	fig_min = lo
	fig_span = hi - lo
	if views.is_empty():
		for i in range(7):
			var pv: PieceView = PieceView.new()
			pv.setup(i, P.WASHI[i])
			pv.grabbed.connect(_on_grab)
			pv.released.connect(_on_release)
			pv.tapped.connect(_on_tap)
			add_child(pv)
			views.append(pv)
	_fit()


func piece_view(i: int) -> PieceView:
	return views[i]


## Figure units to board pixels, and back.
func to_px(u: Vector2) -> Vector2:
	return origin + (u - fig_min) * unit


func to_units(p: Vector2) -> Vector2:
	return fig_min + (p - origin) / unit


## A centre in pixels as a fraction of the board's extent, and back. Stored fractions survive resizing.
func to_fraction(centre: Vector2) -> Array:
	return [clampf(centre.x / extent.x, 0.0, 1.0), clampf(centre.y / extent.y, 0.0, 1.0)]


func from_fraction(at: Array) -> Vector2:
	return Vector2(float(at[0]) * extent.x, float(at[1]) * extent.y)


## Apply the state for the current figure. `pieces` is the saved array of seven piece entries.
func refresh(pieces: Array, selected: int, hint: int, finished: bool, fade: bool, show_guides: bool = true, hint_piece: int = -1) -> void:
	var was_finished := _finished()
	last = {"pieces": pieces, "selected": selected, "finished": finished, "fade": fade and not reduced, "hint_piece": hint_piece}
	hint_slot = hint
	guides = show_guides
	if finished != was_finished:
		_fit()  # the tray folds away or comes back
	else:
		_apply()


func _fit() -> void:
	if figure.is_empty():
		return
	width = maxf(120.0, get_viewport().get_visible_rect().size.x - PAGE_SIDE - SCROLL_RESERVE)
	var span := maxf(fig_span.x, fig_span.y)
	card = width
	# The tray's size follows the card's, so settle the pair in a few passes.
	for _pass in 4:
		unit = (card * (1.0 - 2.0 * MARGIN)) / span
		tray_unit = minf(unit * TRAY_SCALE, (width - 4.0 * GAP) / 10.0)
		if height_budget == INF:
			break
		card = clampf(height_budget - _tray_height(), width * MIN_CARD_SHARE, width)
	unit = (card * (1.0 - 2.0 * MARGIN)) / span
	tray_unit = minf(unit * TRAY_SCALE, (width - 4.0 * GAP) / 10.0)
	card_x = floorf((width - card) * 0.5)
	origin = Vector2(card_x + card * 0.5, card * 0.5) - fig_span * unit * 0.5
	_layout_tray()
	# A finished figure has every piece on the card: its empty tray folds away for the win card.
	extent = Vector2(width, card + (0.0 if _finished() else _tray_height()))
	if not is_equal_approx(custom_minimum_size.y, extent.y):
		custom_minimum_size = Vector2(0.0, extent.y)
	_apply()
	queue_redraw()


func _finished() -> bool:
	return bool(last.get("finished", false))


## Sets the most height the card and tray may take; refits only when it really changes.
func set_height_budget(h: float) -> void:
	if absf(h - height_budget) < 1.0:
		return
	height_budget = h
	_fit()


func _tray_height() -> float:
	return 4.0 * tray_unit + 3.0 * GAP + 6.0


## Two rows: large triangles and the medium triangle on top; small triangles, square and parallelogram below.
func _layout_tray() -> void:
	home = []
	home.resize(7)
	var rows := [[0, 1, 2], [3, 4, 5, 6]]
	var top := card + GAP * 1.5
	var band := 2.0 * tray_unit
	for row in rows:
		var total := GAP * float(row.size() - 1)
		for i in row:
			total += _ext(P.TRAY[i]).x * tray_unit
		var x := (width - total) * 0.5
		for i in row:
			var ext := _ext(P.TRAY[i])
			var box_centre := Vector2(x + ext.x * tray_unit * 0.5, top + band * 0.5)
			home[i] = box_centre - _offset(P.TRAY[i]) * tray_unit
			x += ext.x * tray_unit + GAP
		top += band + GAP


## Bounding-box size of a piece's canonical vertices, in units.
func _ext(t: String) -> Vector2:
	var pts: Array = Rules.PIECES[t]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in pts:
		lo = lo.min(v)
		hi = hi.max(v)
	return hi - lo


## Bounding-box centre minus centroid, in units: lets a centroid be placed so the box sits in its cell.
func _offset(t: String) -> Vector2:
	var pts: Array = Rules.PIECES[t]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var sum := Vector2.ZERO
	for v in pts:
		lo = lo.min(v)
		hi = hi.max(v)
		sum += v
	return (lo + hi) * 0.5 - sum / float(pts.size())


func _apply() -> void:
	if last.is_empty() or figure.is_empty():
		return
	var pieces: Array = last["pieces"]
	var finished: bool = last["finished"]
	var fade: bool = last["fade"]
	for i in range(7):
		var pv: PieceView = views[i]
		var st: Dictionary = pieces[i]
		var slot := int(st["slot"])
		if slot >= 0:
			var sp: Dictionary = figure["pieces"][slot]
			pv.show_piece(sp, unit, to_px(Vector2(float(sp["x"]), float(sp["y"]))), true)
			pv.set_ink(1.0 if finished else 0.0, fade)
		elif st.get("fit") is Array:
			var f: Array = st["fit"]
			pv.show_piece(_placed(i, st), unit, to_px(Vector2(float(f[0]), float(f[1]))), true)
			pv.set_ink(1.0 if finished else 0.0, fade)
		elif st["at"] is Array:
			var at: Array = st["at"]
			pv.show_piece(_placed(i, st), unit, from_fraction(at), false)
		else:
			pv.show_piece(_placed(i, st), tray_unit, home[i], false)
		if slot < 0 and not st.get("fit") is Array:
			pv.set_ink(0.0, false)
		pv.frozen = finished
		pv.is_selected = i == int(last["selected"])
		pv.hinted = i == int(last.get("hint_piece", -1))
	queue_redraw()


## A tray piece's own placement: the tray type with the stored turn and flip, centred at the origin.
func _placed(i: int, st: Dictionary) -> Dictionary:
	return {"type": P.TRAY[i], "rot": int(st["rot"]), "flip": bool(st["flip"]), "x": 0.0, "y": 0.0}


func _pts(sp: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in Rules.vertices(sp):
		out.append(to_px(v))
	return out


func _draw() -> void:
	if figure.is_empty():
		return
	draw_style_box(Look.box(P.CREAM, 22, Color(0, 0, 0, 0), 0, P.SHADOW, 12, Vector2(0.0, 5.0)),
		Rect2(Vector2(card_x, 0.0), Vector2(card, card)))
	# Classic: one solid ink silhouette. Guided: a pale card with every seam drawn.
	for sp in figure["pieces"]:
		var pts := _pts(sp)
		if guides:
			draw_colored_polygon(pts, Color(P.NIGHT, 0.13))
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, Color(P.NIGHT, 0.5), 1.5, true)
		else:
			draw_colored_polygon(_grown(pts, 0.6), P.SILHOUETTE)
	if hint_slot >= 0 and hint_slot < figure["pieces"].size():
		var hp := _pts(figure["pieces"][hint_slot])
		for k in range(hp.size()):
			draw_dashed_line(hp[k], hp[(k + 1) % hp.size()], P.GOLD_EDGE if guides else P.GOLD, 3.0, 8.0)


## Pushes each vertex out from the centroid by `px`, so neighbouring fills meet with no hairline seam.
func _grown(pts: PackedVector2Array, px: float) -> PackedVector2Array:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= float(pts.size())
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + (p - c).normalized() * px)
	return out


func _on_grab(i: int) -> void:
	var pv: PieceView = views[i]
	pv.set_unit(unit)
	pv.move_to_front()
	piece_grabbed.emit(i)


func _on_release(i: int, centre: Vector2) -> void:
	var c := Vector2(clampf(centre.x, 0.0, extent.x), clampf(centre.y, 0.0, extent.y))
	piece_released.emit(i, c)


func _on_tap(i: int) -> void:
	piece_tapped.emit(i)
