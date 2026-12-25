extends Button
## One hole of the star for keyboards, switches and screen readers. Fingers are handled by
## the star itself, which picks the nearest hole that means something.

var hole := -1


func _init() -> void:
	flat = true
	text = ""
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)


func _notification(what: int) -> void:
	if (what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT) and get_parent() is CanvasItem:
		(get_parent() as CanvasItem).queue_redraw()
