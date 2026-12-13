extends Control
## A slim strip showing how many safe squares are open. Not interactive.

const Pal = preload("res://scripts/palette.gd")

var fraction := 0.0:
	set(v):
		fraction = clampf(v, 0.0, 1.0)
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(40, 18)


func _draw() -> void:
	var h := 10.0
	var r := Rect2(Vector2(0, (size.y - h) / 2.0), Vector2(size.x, h))
	var track := StyleBoxFlat.new()
	track.bg_color = Pal.DUG
	track.border_color = Pal.DUG_EDGE
	track.set_border_width_all(1)
	track.set_corner_radius_all(5)
	draw_style_box(track, r)
	if fraction > 0.0:
		var f := StyleBoxFlat.new()
		f.bg_color = Pal.INK
		f.set_corner_radius_all(5)
		draw_style_box(f, Rect2(r.position, Vector2(maxf(h, r.size.x * fraction), h)))
