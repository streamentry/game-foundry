extends Control
## Faint compass-rose watermark drawn over the navy board (decoration only).
## Mouse-transparent; redraws whenever its size changes.

const BRASS := Color("#C9A24B")
const RING_ALPHA := 0.10
const STAR_ALPHA := 0.07


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.46
	if radius <= 4.0:
		return
	draw_arc(centre, radius, 0.0, TAU, 96, Color(BRASS, RING_ALPHA), 1.5, true)
	draw_arc(centre, radius * 0.86, 0.0, TAU, 96, Color(BRASS, RING_ALPHA * 0.6), 1.0, true)
	var points := PackedVector2Array()
	for i in range(8):
		var angle := -PI / 2.0 + i * TAU / 8.0
		var reach := radius * (0.78 if i % 2 == 0 else 0.30)
		points.append(centre + Vector2(cos(angle), sin(angle)) * reach)
	draw_colored_polygon(points, Color(BRASS, STAR_ALPHA))
	draw_circle(centre, radius * 0.06, Color(BRASS, RING_ALPHA))
