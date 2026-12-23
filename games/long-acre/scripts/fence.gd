extends Button
## One place to plant a hedge. A real Button (focus, keyboard, screen reader) whose hit area
## is a diamond around the hedge, so neighbouring targets meet with no gap and no overlap.
## The board draws the hedge; this only draws its focus ring.

var edge := -1
var reach := 24.0
var middle := Vector2.ZERO  # the hedge's midpoint, in this button's space
var along := Vector2.RIGHT
var ring := Color.BLACK


func _init() -> void:
	flat = true
	text = ""
	focus_mode = Control.FOCUS_ALL
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)


func _has_point(p: Vector2) -> bool:
	var d := (p - middle).abs()
	return d.x + d.y <= reach + 0.5


func _draw() -> void:
	if has_focus(true):
		var half := along * reach * 0.78
		var side := along.orthogonal() * 9.0
		var pts := PackedVector2Array([middle - half - side, middle + half - side, middle + half + side, middle - half + side, middle - half - side])
		draw_polyline(pts, ring, 3.0, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()
