extends Control
## Last-move line and the soft hint arrow, drawn above the discs. Ignores the mouse.
const P = preload("res://scripts/palette.gd")

var last_pts: PackedVector2Array = PackedVector2Array()
var hint_pts: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_marks(last: PackedVector2Array, hint: PackedVector2Array) -> void:
	last_pts = last
	hint_pts = hint
	queue_redraw()


func _draw() -> void:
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
