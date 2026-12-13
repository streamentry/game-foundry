extends Button
## A number-pad key. `mark` shows state beyond colour: "value" = the selected square holds
## this number (ring), "note" = it carries this pencil mark (corner dot), "done" = all nine placed (tick).

const P = preload("res://scripts/palette.gd")

var mark := "":
	set(v):
		mark = v
		queue_redraw()
var mark_ink: Color = P.INK


func _draw() -> void:
	match mark:
		"value":
			draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), mark_ink, false, 2.0)
		"note":
			draw_circle(Vector2(12.0, 12.0), 5.0, mark_ink)
		"done":
			var c := Vector2(size.x - 14.0, 14.0)
			draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-2, 5), c + Vector2(6, -5)]), mark_ink, 2.5, true)
