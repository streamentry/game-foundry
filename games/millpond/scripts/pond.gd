extends Control
## The water behind the slate: a few slow rings from one corner. Decoration only.

var colour := Color.WHITE


func _draw() -> void:
	var from := Vector2(size.x * 0.86, size.y * 0.93)
	for i in 6:
		draw_arc(from, 70.0 + i * 58.0, PI, TAU, 96, Color(colour, 0.9 - i * 0.13), 2.0, true)
