extends Control
## Draws a tile's shape (circle, square, triangle, ...) so every tile has a
## symbol that does not depend on colour and needs no font glyph.
const Catalog = preload("res://scripts/catalog.gd")

var code: int = Catalog.EMPTY


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_code(value: int, px: float) -> void:
	code = value
	custom_minimum_size = Vector2(px, px)
	visible = value != Catalog.EMPTY
	queue_redraw()


func _draw() -> void:
	if code == Catalog.EMPTY:
		return
	var shape: String = Catalog.shape_of(code)
	var ink: Color = Catalog.ink_of(code)
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5
	match shape:
		"circle":
			draw_circle(c, r * 0.9, ink)
		"square":
			draw_rect(Rect2(c - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), ink)
		"up":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.9), c + Vector2(-r, r * 0.9)]), ink)
		"down":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, r), c + Vector2(r, -r * 0.9), c + Vector2(-r, -r * 0.9)]), ink)
		"right":
			draw_colored_polygon(PackedVector2Array([c + Vector2(r, 0), c + Vector2(-r * 0.9, -r), c + Vector2(-r * 0.9, r)]), ink)
		"left":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(r * 0.9, -r), c + Vector2(r * 0.9, r)]), ink)
		"diamond":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), ink)
		"star":
			draw_colored_polygon(_star(c, r, r * 0.45, 5), ink)
		"plus":
			var t: float = r * 0.36
			draw_rect(Rect2(c - Vector2(t, r * 0.9), Vector2(t * 2.0, r * 1.8)), ink)
			draw_rect(Rect2(c - Vector2(r * 0.9, t), Vector2(r * 1.8, t * 2.0)), ink)
		"sparkle":
			draw_colored_polygon(_sparkle(c, r), ink)


static func _star(c: Vector2, outer: float, inner: float, points: int) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i in range(points * 2):
		var radius: float = outer if i % 2 == 0 else inner
		var angle: float = -PI * 0.5 + PI * float(i) / float(points)
		out.append(c + Vector2(cos(angle), sin(angle)) * radius)
	return out


static func _sparkle(c: Vector2, r: float) -> PackedVector2Array:
	var waist: float = r * 0.28
	return PackedVector2Array([
		c + Vector2(0, -r), c + Vector2(waist, -waist), c + Vector2(r, 0), c + Vector2(waist, waist),
		c + Vector2(0, r), c + Vector2(-waist, waist), c + Vector2(-r, 0), c + Vector2(-waist, -waist),
	])
