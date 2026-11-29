extends ScrollContainer
## Test double for the page's ScrollContainer. Counts the touch, drag and mouse
## events that reach the page through GUI bubbling. Used only by test_touch.gd.
var reached: int = 0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton:
		reached += 1
