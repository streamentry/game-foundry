extends Control
## Seven days ending today: a ticked disc for a cleared daily deal, an open ring otherwise,
## today underlined. Shape carries the meaning, not only colour.

const DONE := Color("#1B5240")
const OPEN := Color("#3B5247")
const TICK := Color("#FBF7EE")
const TODAY := Color("#8A5E10")
const R := 11.0
const GAP := 14.0

var marks: Array = []


func _init() -> void:
	custom_minimum_size = Vector2(0, 36)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var n := marks.size()
	var x := (size.x - (n * R * 2.0 + (n - 1) * GAP)) / 2.0 + R
	for i in n:
		var c := Vector2(x + i * (R * 2.0 + GAP), R + 2.0)
		if marks[i]:
			draw_circle(c, R, DONE)
			draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1.5, 4), c + Vector2(5.5, -4.5)]), TICK, 2.5, true)
		else:
			draw_arc(c, R - 1.0, 0.0, TAU, 32, OPEN, 2.0, true)
		if i == n - 1:
			draw_line(c + Vector2(-R, R + 6.0), c + Vector2(R, R + 6.0), TODAY, 3.0)
