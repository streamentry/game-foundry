extends Control
## The mark under a run of same-rank cards in your hand: a pill with drawn dots, so the
## state never relies on colour. Three dots on brass: these cards can start a group.
## Two dots on a pale pill: a pair, one more card needed. Mouse-transparent; the
## accessible name says what it is.

var kind := "set"
var tint := Color("#CFA24A")
var ink := Color("#1B1A14")


func setup(k: String, t: Color, i: Color, description: String) -> void:
	kind = k
	tint = t
	ink = i
	accessibility_name = description
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	queue_redraw()


func _draw() -> void:
	var pill := StyleBoxFlat.new()
	pill.bg_color = tint
	pill.set_corner_radius_all(int(size.y / 2.0))
	pill.anti_aliasing = true
	draw_style_box(pill, Rect2(Vector2.ZERO, size))
	var c := size / 2.0
	var n := 3 if kind == "set" else 2
	for k in n:
		draw_circle(Vector2(c.x + (k - (n - 1) / 2.0) * 9.0, c.y), 3.2, ink)
