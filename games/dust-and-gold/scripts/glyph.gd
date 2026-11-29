extends Control
## A small ink shape that sits beside a status value, so each value has a shape cue as
## well as its text. 0 circle (beauty), 1 triangle (peak), 2 ring (banked), 3 square (placements),
## 4 dots (dust), 5 diamond (garden).

const Palette = preload("res://scripts/palette.gd")
const SIZE_PX: float = 16.0

var shape: int = 0


func _init(next_shape: int = 0) -> void:
	shape = next_shape
	custom_minimum_size = Vector2(SIZE_PX, SIZE_PX)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var radius: float = SIZE_PX * 0.42
	if shape == 0:
		draw_circle(centre, radius, Palette.INK)
	elif shape == 1:
		draw_colored_polygon(PackedVector2Array([
			centre + Vector2(0.0, -radius), centre + Vector2(radius, radius * 0.8), centre + Vector2(-radius, radius * 0.8),
		]), Palette.INK)
	elif shape == 2:
		draw_arc(centre, radius, 0.0, TAU, 32, Palette.INK, 3.0)
	elif shape == 3:
		draw_rect(Rect2(centre - Vector2(radius, radius), Vector2(radius, radius) * 2.0), Palette.INK)
	elif shape == 4:
		for offset in [Vector2(-0.5, -0.3), Vector2(0.3, -0.5), Vector2(0.0, 0.4)]:
			draw_circle(centre + (offset as Vector2) * SIZE_PX, 2.5, Palette.INK)
	else:
		draw_colored_polygon(PackedVector2Array([
			centre + Vector2(0.0, -radius), centre + Vector2(radius, 0.0),
			centre + Vector2(0.0, radius), centre + Vector2(-radius, 0.0),
		]), Palette.INK)
