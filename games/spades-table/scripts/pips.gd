extends Control
const I18n = preload("res://scripts/i18n.gd")
## Bid and tricks as shapes, not words: one ring per trick bid, filled as tricks
## are won; tricks past the bid show as small squares (bags). A Nil bid draws a
## "Nil" pill that crosses out once the Nil player takes a trick. Before the bid
## the strip shows three small dots (waiting). The accessible name says it all.

var bid := -1
var taken := 0
var ink := Color("#EAF1EC")
var fill := Color("#F2C14E")
var bad := Color("#E07A5F")
var font: Font = null
var dot := 9.0


func set_state(b: int, t: int) -> void:
	if b == bid and t == taken:
		return
	bid = b
	taken = t
	if bid < 0:
		accessibility_name = I18n.t("Waiting to bid")
	elif bid == 0:
		accessibility_name = I18n.t("Nil, took %d") % taken
	else:
		accessibility_name = I18n.t("Bid %d, took %d") % [bid, taken]
	tooltip_text = accessibility_name
	queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(0, dot + 4)


func _draw() -> void:
	var y := size.y * 0.5
	var step := dot + 3.0
	var n := maxi(bid, 0)
	var extra := maxi(0, taken - n) if bid > 0 else 0
	var count := n + extra
	var start := (size.x - (count * step - 3.0)) * 0.5 if count > 0 else size.x * 0.5
	if bid < 0:
		for i in 3:
			draw_circle(Vector2(size.x * 0.5 + (i - 1) * 8.0, y), 2.0, Color(ink, 0.7))
		return
	if bid == 0:
		var f: Font = font if font != null else get_theme_default_font()
		var w := f.get_string_size(I18n.t("Nil"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var pill := Rect2(Vector2((size.x - w) * 0.5 - 8, y - 11), Vector2(w + 16, 22))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = ink if taken == 0 else bad
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(11)
		draw_style_box(sb, pill)
		draw_string(f, pill.position + Vector2(8, 16), I18n.t("Nil"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		if taken > 0:
			draw_line(pill.position + Vector2(4, pill.size.y - 3), pill.end - Vector2(4, pill.size.y - 3), bad, 2.5)
		return
	for i in n:
		var c := Vector2(start + i * step + dot * 0.5, y)
		if i < taken:
			draw_circle(c, dot * 0.5, fill)
		draw_arc(c, dot * 0.5, 0, TAU, 20, ink, 1.6, true)
	for k in extra:
		var x := start + (n + k) * step
		draw_rect(Rect2(Vector2(x + 1.5, y - dot * 0.35), Vector2(dot * 0.7, dot * 0.7)), bad)
