extends Control
## Progress ring for stillness rooms. Drawn in shape and fill, so it reads without
## colour. Hidden in rooms that have no idle-time koan.

const Palette = preload("res://scripts/palette.gd")

var fraction: float = 0.0


func set_fraction(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	if is_equal_approx(clamped, fraction):
		return
	fraction = clamped
	queue_redraw()


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	var c: Vector2 = size * 0.5
	var radius: float = side * 0.5 - 5.0
	draw_arc(c, radius, 0.0, TAU, 48, Palette.RING_TRACK, 8.0)
	if fraction > 0.0:
		draw_arc(c, radius, -PI * 0.5, -PI * 0.5 + TAU * fraction, 48, Palette.RING_FILL, 8.0)
	draw_circle(c, 3.0, Palette.INK)
