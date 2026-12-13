extends Control
## The mark under a group in your hand: a pill in brass (run) or sage (set) with a
## drawn icon, so the kind of group never relies on colour. A run shows three rising
## steps, a set shows three equal dots. Purely visual and mouse-transparent; the
## accessible description names the group.

var kind := "run"
var tint := Color("#D9A441")
var ink := Color("#241018")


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
	if kind == "run":
		for k in 3:
			var h := 5.0 + 3.5 * k
			draw_rect(Rect2(c.x - 11.0 + k * 8.0, c.y + 6.0 - h, 6.0, h), ink)
	else:
		for k in 3:
			draw_circle(Vector2(c.x - 9.0 + k * 9.0, c.y), 3.2, ink)
