extends Control
## Fields sown so far, wheat from the left and flax from the right. The notch is halfway:
## the side that crosses it has won.

var host = null


func _draw() -> void:
	if host == null or host.st.is_empty():
		return
	var pal: Dictionary = host.pal
	if is_layout_rtl():  # keep each crop under its own plaque
		draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
	var total := float(host.st["n"] * host.st["n"])
	var bar := Rect2(2, 4, size.x - 4, 8)
	draw_style_box(_box(pal["panel"], pal["guide"]), bar)
	var a: float = bar.size.x * host.st["score"][0] / total
	var b: float = bar.size.x * host.st["score"][1] / total
	if a > 0.0:
		draw_style_box(_box(pal["wheat"], pal["wheat_mark"]), Rect2(bar.position, Vector2(maxf(a, 8.0), 8)))
	if b > 0.0:
		draw_style_box(_box(pal["flax"], pal["flax_mark"]), Rect2(Vector2(bar.end.x - maxf(b, 8.0), bar.position.y), Vector2(maxf(b, 8.0), 8)))
	draw_line(Vector2(size.x / 2.0, 0), Vector2(size.x / 2.0, 16), pal["ink"], 3.0)


func _box(fill: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	return s
