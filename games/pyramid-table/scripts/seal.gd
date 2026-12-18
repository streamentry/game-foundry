extends Control
## Milestone seal: a scalloped disc with an inner ring and the mark number. It scales in once
## (0.6 to 1.0) unless reduced motion is on, and always ends at exactly scale 1.0.

## Disc, edge and ring, and number. The edge colour on the disc is about 3.5:1, so the
## number uses INK (about 7.8:1 on the disc).
const DISC := Color("#F5A524")
const EDGE := Color("#7A4E06")
const NUMBER := Color("#1C2230")

var mark := 1
var dia := 72.0
var font: Font = null


func setup(m: int, px: float, f: Font, animate: bool, a11y: String) -> void:
	mark = m
	dia = px
	font = f
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	pivot_offset = Vector2(px, px) * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	accessibility_name = a11y
	add_to_group("seal")
	if animate:
		scale = Vector2(0.6, 0.6)
		_animate_in.call_deferred()


func _animate_in() -> void:
	if not is_inside_tree():
		scale = Vector2.ONE
		return
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var c := Vector2(dia, dia) * 0.5
	var r := dia * 0.5 - 2.0
	var pts := PackedVector2Array()
	var n := 160
	for i in n:
		var t := TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(t), sin(t)) * r * (0.94 + 0.06 * cos(16.0 * t)))
	draw_colored_polygon(pts, DISC)
	pts.append(pts[0])
	draw_polyline(pts, EDGE, 2.0, true)
	if dia >= 48.0:
		draw_arc(c, r * 0.78, 0.0, TAU, 64, EDGE, 2.0, true)
	if font != null:
		var txt := str(mark)
		var fs := 16 if dia < 48.0 else (20 if txt.length() >= 3 else 26)
		draw_string(font, Vector2(0.0, c.y + fs * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, dia, fs, NUMBER)
