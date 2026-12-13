extends Button
## A tool key with a drawn icon above a plain label. `lit` adds a filled dot so the
## on state of a toggle (Notes) is a shape, not only a colour.

const Icons = preload("res://scripts/icons.gd")
const P = preload("res://scripts/palette.gd")

var kind := ""
var icon_font: Font = null
var icon_ink: Color = P.INK
var icon_accent: Color = P.VIOLET
var lit := false:
	set(v):
		lit = v
		queue_redraw()


func _draw() -> void:
	var u := 26.0
	var box := Rect2(Vector2((size.x - u) / 2.0, 3.0), Vector2(u, u))
	var ink := icon_ink if not disabled else icon_ink.lerp(P.PAPER_DEEP, 0.55)
	Icons.draw(self, kind, box, icon_font, ink, icon_accent)
	if lit:
		draw_circle(Vector2(size.x - 11.0, 11.0), 5.0, icon_accent if not has_theme_color_override("font_pressed_color") else icon_ink)
