extends Control
## A small stone drawn in the tray, the colour of the stones a bowl took.

const Art = preload("res://scripts/board_art.gd")

var palette: Dictionary = {}
var stone := 1  # 1 black, 2 white


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if palette.is_empty():
		return
	var r := minf(size.x, size.y) / 2.0 - 1.0
	Art._stone(self, palette, size / 2.0, r, stone, 1.0, 3)
	if stone == 1:  # a black stone on the dark page of the dusk look still has an edge
		draw_arc(size / 2.0, r, 0.0, TAU, 24, palette["soft"], 1.5, true)
