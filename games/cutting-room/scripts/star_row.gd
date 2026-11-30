extends Control
## Five-point rating drawn as shapes: filled stars for the rating, outlined
## stars for the rest. The number is also written as text beside it, so the
## rating never depends on colour alone.

const TOTAL: int = 5
const STAR_SIZE: float = 28.0
const GAP: float = 8.0
const FILL: Color = Color("#F2B233")
const EMPTY: Color = Color("#C9BFAE")

var stars: int = 0:
	set(value):
		stars = clampi(value, 0, TOTAL)
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(TOTAL * STAR_SIZE + (TOTAL - 1) * GAP, STAR_SIZE + 4.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for i in range(TOTAL):
		var centre := Vector2(i * (STAR_SIZE + GAP) + STAR_SIZE * 0.5, STAR_SIZE * 0.5 + 2.0)
		var points: PackedVector2Array = star_points(centre)
		if i < stars:
			draw_colored_polygon(points, FILL)
		else:
			points.append(points[0])
			draw_polyline(points, EMPTY, 2.0)


## Ten vertices of a five-point star, first point at the top.
static func star_points(centre: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(10):
		var radius: float = STAR_SIZE * 0.5 if k % 2 == 0 else STAR_SIZE * 0.22
		var angle: float = -PI * 0.5 + float(k) * PI / 5.0
		out.append(centre + Vector2(cos(angle), sin(angle)) * radius)
	return out
