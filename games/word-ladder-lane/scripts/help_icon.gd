extends Control
## Small drawings for the "?" sheet: the three steps and every mark on the ladder.
const Look = preload("res://scripts/look.gd")
var kind := ""


func _init(what: String = "") -> void:
	kind = what
	custom_minimum_size = Vector2(64, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _tile(box: Rect2, letter: String, fill: Color, ink: Color, edge: Color, wide := 3.0) -> void:
	draw_rect(box, fill)
	draw_rect(box, edge, false, wide)
	var px := int(box.size.y * 0.62)
	draw_string(Look.SERIF, Vector2(box.position.x, box.get_center().y + px * 0.36), letter, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, px, ink)


func _draw() -> void:
	var mid := size / 2.0
	var tile := Rect2(mid - Vector2(19, 21), Vector2(38, 42))
	match kind:
		"tile":
			_tile(tile, "R", Look.SURFACE, Look.INK, Look.ACCENT, 5.0)
			draw_colored_polygon(PackedVector2Array([mid + Vector2(-7, 18), mid + Vector2(7, 18), mid + Vector2(0, 11)]), Look.ACCENT)
		"wheel":
			draw_arc(Vector2(mid.x, size.y + 4.0), 34.0, PI, TAU, 40, Look.RAIL, 18.0, true)
			for i in 3:
				var way := Vector2.from_angle(-PI / 2.0 + (i - 1) * 0.7)
				var at := Vector2(mid.x, size.y + 4.0) + way * 34.0
				draw_circle(at, 9.0 if i != 1 else 11.0, Look.ACCENT if i == 1 else Look.SURFACE, true, -1.0, true)
		"climb":
			draw_circle(mid, 21.0, Look.ACCENT, true, -1.0, true)
			draw_line(mid + Vector2(0, 11), mid + Vector2(0, -9), Look.ACCENT_INK, 4.0, true)
			draw_polyline(PackedVector2Array([mid + Vector2(-8, -2), mid + Vector2(0, -10), mid + Vector2(8, -2)]), Look.ACCENT_INK, 4.0, true)
		"rung":
			draw_line(Vector2(6, mid.y + 2), Vector2(size.x - 6, mid.y + 2), Look.RAIL_DARK, 10.0)
			draw_line(Vector2(6, mid.y), Vector2(size.x - 6, mid.y), Look.RAIL, 8.0)
		"plank":
			draw_rect(Rect2(4, mid.y - 13, size.x - 8, 26), Look.SIGN)
			draw_rect(Rect2(4, mid.y - 13, size.x - 8, 26), Look.RAIL, false, 2.0)
			draw_string(Look.SERIF, Vector2(4, mid.y + 7), "FIRE", HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, 19, Look.SURFACE)
		"changed":
			_tile(tile, "N", Look.CHANGED, Look.SURFACE, Look.SURFACE, 2.0)
		"match":
			draw_rect(tile.grow(4), Look.SIGN)
			_tile(tile.grow(-3), "E", Look.SURFACE, Look.INK, Look.SURFACE, 1.0)
		"flag":
			draw_line(mid + Vector2(-9, -17), mid + Vector2(-9, 17), Look.SURFACE, 3.0, true)
			draw_colored_polygon(PackedVector2Array([mid + Vector2(-8, -17), mid + Vector2(13, -9), mid + Vector2(-8, 0)]), Look.ACCENT)
