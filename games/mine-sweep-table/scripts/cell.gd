extends Button
## One square of the board. A real Button (focus, keyboard, accessibility, `pressed`) that draws its
## own face. Kinds: hidden, flag, num, open (an empty opened square), mine, boom, wrong.
## Every state differs by shape as well as colour: a hidden square is a raised tile, an opened one
## sits flat; a number carries a row of dots that repeats its count; flags and mines are icons.

const Pal = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")

var kind := "hidden":
	set(v):
		kind = v
		queue_redraw()
var num := 0:
	set(v):
		num = v
		queue_redraw()
var lit := false:       # the square the hint opened
	set(v):
		lit = v
		queue_redraw()
var clue := false:      # the number behind the hint
	set(v):
		clue = v
		queue_redraw()
var font: Font = null
var high_contrast := false


func setup(f: Font) -> void:
	font = f
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(44, 44)
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)


## For help illustrations: a fixed look that ignores taps.
func make_static(kind_name: String, number: int, px: float = 40.0) -> Button:
	kind = kind_name
	num = number
	custom_minimum_size = Vector2(px, px)
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func _face(fill: Color, edge: Color, radius: int, border: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb


func _draw() -> void:
	var u := minf(size.x, size.y)
	var r := Rect2(Vector2(1.5, 1.5), size - Vector2(3, 3))
	var rad := int(maxf(5.0, u * 0.14))
	var raised := kind == "hidden" or kind == "flag"
	if raised:
		var down := 2.0 if (is_pressed() or get_draw_mode() == DRAW_PRESSED) else 0.0
		var lip := 3.0 if down == 0.0 else 1.0
		draw_style_box(_face(Pal.TILE_LIP, Pal.TILE_EDGE, rad, 1), r)
		var top := Rect2(r.position + Vector2(0, down), r.size - Vector2(0, lip + down))
		draw_style_box(_face(Pal.PAPER, Pal.TILE_EDGE, rad, 1), top)
		draw_line(top.position + Vector2(rad, 2.5), top.position + Vector2(top.size.x - rad, 2.5), Color(1, 1, 1, 0.65), 1.5)
		if kind == "flag":
			var ir := Rect2(top.position + top.size * 0.14, top.size * 0.72)
			Icons.draw(self, "pennant", ir, Pal.INK, Pal.PERSIMMON)
	else:
		var fill := Pal.DUG
		var edge := Pal.DUG_EDGE
		if kind == "boom":
			fill = Pal.PERSIMMON
			edge = Pal.PERSIMMON_DEEP
		draw_style_box(_face(fill, edge, rad, 1), r)
		if kind != "boom":
			draw_line(r.position + Vector2(rad, 3), r.position + Vector2(r.size.x - rad, 3), Color(0.35, 0.28, 0.12, 0.20), 2.0)
		var ir2 := Rect2(r.position + r.size * 0.16, r.size * 0.68)
		match kind:
			"mine":
				Icons.draw(self, "burr", ir2, Pal.INK, Pal.PERSIMMON)
			"boom":
				Icons.draw(self, "burr", ir2, Pal.INK, Pal.PAPER_LIGHT)
			"wrong":
				Icons.draw(self, "pennant", Rect2(r.position + r.size * 0.14, r.size * 0.72), Pal.INK, Pal.PERSIMMON)
				Icons.draw(self, "cross", Rect2(r.position + r.size * 0.12, r.size * 0.76), Pal.PERSIMMON_DEEP, Pal.PERSIMMON_DEEP)
			"num":
				_draw_number(r)
	if lit:
		var ring := _face(Color(0, 0, 0, 0), Pal.PERSIMMON, rad + 2, 4)
		ring.draw_center = false
		draw_style_box(ring, Rect2(Vector2(0.5, 0.5), size - Vector2(1, 1)))
		var c := Vector2(size.x - u * 0.16, u * 0.16)
		var sr := u * 0.16
		var star := PackedVector2Array()
		for k in 8:
			var a := TAU * k / 8.0 - PI / 2.0
			var rad_k := sr if k % 2 == 0 else sr * 0.38
			star.append(c + Vector2(cos(a), sin(a)) * rad_k)
		draw_colored_polygon(star, Pal.PERSIMMON_DEEP)
	if clue:
		var q := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		var col := Pal.INK
		draw_dashed_line(q.position, Vector2(q.end.x, q.position.y), col, 2.5, 6.0)
		draw_dashed_line(Vector2(q.end.x, q.position.y), q.end, col, 2.5, 6.0)
		draw_dashed_line(q.end, Vector2(q.position.x, q.end.y), col, 2.5, 6.0)
		draw_dashed_line(Vector2(q.position.x, q.end.y), q.position, col, 2.5, 6.0)
	if has_focus():
		var f := _face(Color(0, 0, 0, 0), Pal.INK, rad + 2, 3)
		f.draw_center = false
		draw_style_box(f, Rect2(Vector2(0.5, 0.5), size - Vector2(1, 1)))


func _draw_number(r: Rect2) -> void:
	var n := clampi(num, 1, 8)
	var col: Color = Pal.INK if high_contrast else Pal.NUMBER_INK[n]
	var fs := int(size.y * 0.50)
	var f: Font = font if font != null else ThemeDB.fallback_font
	var asc := f.get_ascent(fs)
	var desc := f.get_descent(fs)
	var cy := r.position.y + r.size.y * 0.43
	var base := Vector2(r.position.x, cy + (asc - desc) / 2.0)
	draw_string(f, base, str(n), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)
	# A dot for every mine: the count in shape as well as in colour and digit.
	var per_row := 4
	var rows := 1 if n <= per_row else 2
	var rad := maxf(1.8, size.y * 0.035)
	var gap := rad * 3.0
	for k in n:
		var row := k / per_row
		var in_row := mini(per_row, n - row * per_row)
		var col_i := k % per_row
		var x := r.position.x + r.size.x * 0.5 + (col_i - (in_row - 1) / 2.0) * gap
		var y := r.position.y + r.size.y * (0.80 if rows == 1 else 0.74) + row * gap
		draw_circle(Vector2(x, y), rad, col)
