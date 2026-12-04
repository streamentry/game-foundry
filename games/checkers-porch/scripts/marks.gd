extends Control
## Last-move line, the soft hint arrow, and the "Taken here" marks (a faint dashed ring with a
## small cross on each square where your piece was taken), drawn above the discs. Ignores the mouse.
const P = preload("res://scripts/palette.gd")
const DASH_SEGMENTS := 12

var last_pts: PackedVector2Array = PackedVector2Array()
var hint_pts: PackedVector2Array = PackedVector2Array()
var taken_pts: PackedVector2Array = PackedVector2Array()
## Set by board.gd (cell * 0.32) before set_marks; the cross uses the same scale (0.14 / 0.32 of it).
var radius := 14.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_marks(last: PackedVector2Array, hint: PackedVector2Array, taken: PackedVector2Array = PackedVector2Array()) -> void:
	last_pts = last
	hint_pts = hint
	taken_pts = taken
	queue_redraw()


func _draw() -> void:
	for p in taken_pts:
		_draw_taken(p)
	if last_pts.size() >= 2:
		draw_polyline(last_pts, Color(P.IVORY, 0.85), 3.0, true)
		for p in last_pts:
			draw_circle(p, 4.0, Color(P.IVORY, 0.95))
	if hint_pts.size() >= 2:
		var tail := hint_pts[0]
		var tip := hint_pts[hint_pts.size() - 1]
		draw_polyline(hint_pts, Color(P.BRASS, 0.85), 6.0, true)
		var dir := (tip - tail).normalized() if tip != tail else Vector2.UP
		var side := dir.orthogonal()
		var head := PackedVector2Array([tip + dir * 6.0, tip - dir * 12.0 + side * 10.0, tip - dir * 12.0 - side * 10.0])
		draw_colored_polygon(head, Color(P.BRASS, 0.9))


## Dashed ring (every other arc segment) and a small cross. Shapes only, no animation.
func _draw_taken(p: Vector2) -> void:
	var step := TAU / DASH_SEGMENTS
	var ring := Color(P.IVORY, 0.55)
	for k in DASH_SEGMENTS:
		if k % 2 == 0:
			draw_arc(p, radius, k * step, (k + 1) * step, 4, ring, 2.0, true)
	var h := radius * 0.4375
	var cross := Color(P.IVORY, 0.7)
	draw_line(p + Vector2(-h, -h), p + Vector2(h, h), cross, 2.5, true)
	draw_line(p + Vector2(-h, h), p + Vector2(h, -h), cross, 2.5, true)
