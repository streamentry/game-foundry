extends Button
## A button with a drawn icon above a short label (or an icon alone). The icon is a vector from
## icons.gd; the label is the button's own text, so scaling, contrast and accessibility all apply.

const Icons = preload("res://scripts/icons.gd")

var icon_kind := "":
	set(v):
		icon_kind = v
		queue_redraw()
var icon_ink := Color("#1E2A38"):
	set(v):
		icon_ink = v
		queue_redraw()
var icon_accent := Color("#D9532B"):
	set(v):
		icon_accent = v
		queue_redraw()
var icon_px := 24.0


func _draw() -> void:
	if icon_kind == "":
		return
	var px := minf(icon_px, size.y - 8.0)
	var top := 4.0 if text != "" else (size.y - px) / 2.0
	var rect := Rect2(Vector2((size.x - px) / 2.0, top), Vector2(px, px))
	var ink := icon_ink if not disabled else icon_ink.lerp(Color("#E8DCBF"), 0.55)
	Icons.draw(self, icon_kind, rect, ink, icon_accent if not disabled else icon_accent.lerp(Color("#E8DCBF"), 0.55))
