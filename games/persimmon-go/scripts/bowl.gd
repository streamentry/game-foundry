extends Control
## One bowl, drawn from above: a dark wooden ring, and inside it a natural heap of its owner's
## stones (black or shell), so whose bowl it is shows at a glance. The captures and the name are
## drawn by tray.gd under it.

const Art = preload("res://scripts/board_art.gd")

## Offsets of the heap's stones, in heap radii, back to front by height. Fixed, so it never jumps.
const HEAP := [Vector2(0.0, -0.45), Vector2(-0.5, -0.2), Vector2(0.5, -0.22), Vector2(-0.25, 0.1),
	Vector2(0.28, 0.12), Vector2(0.0, -0.05), Vector2(-0.55, 0.38), Vector2(0.55, 0.4), Vector2(0.0, 0.42),
	Vector2(-0.2, -0.62), Vector2(0.22, -0.66)]

var palette: Dictionary = {}
var heap_colour := 1  # the colour of the heap: 1 black, 2 white


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if palette.is_empty():
		return
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0 - 1.0
	var wood: Color = palette["wood"]
	draw_circle(c, r, wood)
	draw_circle(c + Vector2(-r * 0.05, -r * 0.07), r * 0.92, wood.lightened(0.12))
	draw_circle(c, r * 0.82, wood.darkened(0.32))
	draw_arc(c, r * 0.97, PI * 1.05, PI * 1.6, 24, Color(1, 1, 1, 0.16), 2.0, true)
	var heap_r := r * 0.6
	var s := heap_r * 0.36
	for i in HEAP.size():
		var at: Vector2 = c + HEAP[i] * heap_r
		Art._stone(self, palette, at, s, heap_colour, 1.0, i + 1)
