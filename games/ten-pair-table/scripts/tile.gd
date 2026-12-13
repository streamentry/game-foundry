extends Button
## One digit tile: a real Button (focus, keyboard, accessibility, hit-testing) that draws
## itself. The digit is always paired with a dice-style cluster of dots, so colour is never
## the only cue. A picked tile is raised, filled saffron, ringed and notched; a hinted tile
## carries a dashed ring. The whole cell is the touch target; the face is inset a little.

const Display = preload("res://scripts/kit/display.gd")
const DOTS := {
	1: [[1, 1]],
	2: [[0, 0], [2, 2]],
	3: [[0, 0], [1, 1], [2, 2]],
	4: [[0, 0], [2, 0], [0, 2], [2, 2]],
	5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]],
	6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]],
	7: [[0, 0], [2, 0], [0, 1], [1, 1], [2, 1], [0, 2], [2, 2]],
	8: [[0, 0], [1, 0], [2, 0], [0, 1], [2, 1], [0, 2], [1, 2], [2, 2]],
	9: [[0, 0], [1, 0], [2, 0], [0, 1], [1, 1], [2, 1], [0, 2], [1, 2], [2, 2]],
}
const INSET := 2.0

var value := 1:
	set(v):
		value = v
		queue_redraw()
var lifted := false:
	set(v):
		lifted = v
		queue_redraw()
var hinted := false:
	set(v):
		hinted = v
		queue_redraw()
var look: Dictionary = {}


func setup(v: int, l: Dictionary) -> void:
	value = v
	look = l
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)
	queue_redraw()


func state_name() -> String:
	var s := "%d, %d dots" % [value, value]
	if lifted:
		s += ", picked"
	elif hinted:
		s += ", hint"
	return s


func _draw() -> void:
	accessibility_name = state_name()
	tooltip_text = accessibility_name
	var hc := Display.high_contrast
	var face: Color = Color.WHITE if hc else look.get("face", Color("#8DB39A"))
	var ink: Color = Color.BLACK if hc else look.get("ink", Color("#1B261F"))
	var pick: Color = look.get("select", Color("#F0B13A"))
	var ring: Color = look.get("ring", Color("#F5EBDD"))
	var edge: Color = Color.BLACK if hc else look.get("edge", Color("#5E7F69"))
	var r := Rect2(Vector2.ZERO, size).grow(-INSET)
	if lifted:
		r.position.y -= 4.0
	var sh := StyleBoxFlat.new()
	sh.bg_color = Color(0, 0, 0, 0.34 if lifted else 0.22)
	sh.set_corner_radius_all(10)
	sh.anti_aliasing = true
	draw_style_box(sh, Rect2(r.position + Vector2(0, 7 if lifted else 3), r.size))
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(10)
	sb.anti_aliasing = true
	sb.bg_color = pick if lifted else face
	sb.border_color = ring if lifted else edge
	sb.set_border_width_all(3 if lifted else (2 if hc else 1))
	if has_focus():
		sb.border_color = ring
		sb.set_border_width_all(3)
	draw_style_box(sb, r)
	var f: Font = look.get("font", get_theme_default_font())
	var px := int(clampf(r.size.y * 0.58, 24, 34))
	if Display.large_text:
		px = int(px * 1.2)
	var txt := str(value)
	var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	draw_string(f, r.position + Vector2((r.size.x - ts.x) / 2.0, r.size.y * 0.58 - (px * 0.12 if Display.large_text else 0.0)), txt,
		HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	_draw_dots(r, ink)
	if lifted:
		var tri := PackedVector2Array([r.position + Vector2(r.size.x - 13, 3), r.position + Vector2(r.size.x - 3, 3),
			r.position + Vector2(r.size.x - 3, 13)])
		draw_colored_polygon(tri, ink)
	if hinted and not lifted:
		var g := r.grow(3.0)
		var w := 3.0
		for seg in [[g.position, Vector2(g.end.x, g.position.y)], [Vector2(g.end.x, g.position.y), g.end],
				[g.end, Vector2(g.position.x, g.end.y)], [Vector2(g.position.x, g.end.y), g.position]]:
			draw_dashed_line(seg[0], seg[1], ring, w, 6.0)


func _draw_dots(r: Rect2, ink: Color) -> void:
	var step := clampf(r.size.y * 0.105, 4.6, 6.4)
	var rad := step * 0.34
	var cx := r.position.x + r.size.x / 2.0
	var top := r.position.y + r.size.y - step * 2.0 - 6.0
	for d in DOTS.get(value, []):
		draw_circle(Vector2(cx + (d[0] - 1) * step, top + d[1] * step), rad, Color(ink, 0.82))


func _notification(what: int) -> void:
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
		queue_redraw()
