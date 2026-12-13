extends Control
## A drawn icon on its own (mine counter, clock, stamp). Not interactive.

const Icons = preload("res://scripts/icons.gd")

var kind := "burr":
	set(v):
		kind = v
		queue_redraw()
var ink := Color("#1E2A38"):
	set(v):
		ink = v
		queue_redraw()
var accent := Color("#D9532B"):
	set(v):
		accent = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


func _draw() -> void:
	Icons.draw(self, kind, Rect2(Vector2.ZERO, size), ink, accent)
