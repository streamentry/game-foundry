extends Control
## One disc on a dark square: a man or a king, with selection, movable and destination
## marks. Drawn in code from palette tokens. Kings carry a double ring and a crown, so
## the rank never depends on colour alone. Ignores the mouse; the square button takes taps.
const P = preload("res://scripts/palette.gd")

var value: int = 0
var selected: bool = false
var ringed: bool = false
var dest: bool = false
var at_risk: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_state(v: int, sel: bool, ring: bool, target: bool) -> void:
	if v == value and sel == selected and ring == ringed and target == dest:
		return
	value = v
	selected = sel
	ringed = ring
	dest = target
	queue_redraw()


## Marks a piece the other side could jump next turn (drawn as a notch on the rim).
func set_risk(on: bool) -> void:
	if on == at_risk:
		return
	at_risk = on
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var rad := s * 0.36
	var c := size * 0.5
	if value == 0:
		if dest:
			draw_circle(c, s * 0.12, P.BRASS)
			draw_arc(c, s * 0.12, 0.0, TAU, 24, P.BRASS_EDGE, 1.5, true)
		return
	if selected:
		c.y -= 3.0
	if ringed:
		_dashed_ring(c, rad + 6.0)
	if selected:
		draw_arc(c, rad + 6.0, 0.0, TAU, 48, P.BRASS, 3.0, true)
	var dark := value > 0
	draw_circle(c + Vector2(0, 2.5), rad, P.SHADOW)
	draw_circle(c, rad, P.INK if dark else P.IVORY)
	draw_arc(c, rad, 0.0, TAU, 48, P.IVORY if dark else P.BRASS_EDGE, 2.5, true)
	var ring := P.RING_DARK if dark else P.RING_LIGHT
	draw_arc(c, rad - 4.0, 0.0, TAU, 40, ring, 2.0, true)
	if absi(value) == 2:
		draw_arc(c, rad - 8.0, 0.0, TAU, 40, ring, 2.0, true)
		_crown(c, rad, P.BRASS if dark else P.BRASS_EDGE)
	if at_risk:
		_notch(c, rad)


## A small triangle on the top rim, apex pointing inward: a shape cue, not colour alone.
func _notch(c: Vector2, rad: float) -> void:
	var h := rad * 0.7
	var w := rad * 0.6
	var top := c.y - rad - rad * 0.3
	var a := Vector2(c.x - w, top)
	var b := Vector2(c.x + w, top)
	var tip := Vector2(c.x, top + h)
	draw_colored_polygon(PackedVector2Array([a, b, tip]), P.LANTERN)
	draw_polyline(PackedVector2Array([a, b, tip, a]), P.INK, 2.0, true)


func _dashed_ring(c: Vector2, r: float) -> void:
	var segments := 20
	for k in segments:
		if k % 2 == 0:
			draw_arc(c, r, k * TAU / segments, (k + 1) * TAU / segments, 4, P.BRASS, 2.5, true)


func _crown(c: Vector2, rad: float, color: Color) -> void:
	var w := rad * 0.5
	var h := rad * 0.4
	var pts := PackedVector2Array([
		c + Vector2(-w, h * 0.5), c + Vector2(-w, -h * 0.25), c + Vector2(-w * 0.5, h * 0.1),
		c + Vector2(0, -h * 0.7), c + Vector2(w * 0.5, h * 0.1), c + Vector2(w, -h * 0.25),
		c + Vector2(w, h * 0.5),
	])
	draw_colored_polygon(pts, color)
