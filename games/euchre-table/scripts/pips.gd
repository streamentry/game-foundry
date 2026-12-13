extends Control
## Progress as shapes, not words: a row of rings, filled as they are earned. On a
## seat chip the five rings are tricks won, with the trump suit's glyph in front
## of the caller's row; on a team plaque the rings run up to the target score.
## A seat sitting out (partner of a lone caller) draws a dash. The accessible
## name says it all.

var total := 5
var filled := 0
var mark := ""  # trump glyph shown before the rings, "" for none
var mark_col := Color.WHITE
var sit_out := false
var label := ""  # accessible noun, e.g. "tricks" or "points"
var ink := Color("#EAF1EC")
var fill := Color("#E8A93C")
var font: Font = null
var dot := 9.0


func set_state(t: int, f: int, m: String = "", out: bool = false) -> void:
	if t == total and f == filled and m == mark and out == sit_out and accessibility_name != "":
		return
	total = t
	filled = f
	mark = m
	sit_out = out
	if sit_out:
		accessibility_name = "Sitting out"
	else:
		accessibility_name = "%d of %d %s%s" % [filled, total, label, ", called trump" if mark != "" else ""]
	tooltip_text = accessibility_name
	queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(0, dot + 4)


func _draw() -> void:
	var y := size.y * 0.5
	if sit_out:
		draw_line(Vector2(size.x * 0.5 - 12, y), Vector2(size.x * 0.5 + 12, y), Color(ink, 0.8), 3.0)
		return
	var step := dot + 3.0
	var mark_w := 0.0
	var f: Font = font if font != null else get_theme_default_font()
	if mark != "":
		mark_w = f.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 5.0
	var count := total
	var start := (size.x - (count * step - 3.0 + mark_w)) * 0.5 + mark_w
	if mark != "":
		draw_string(f, Vector2(start - mark_w, y + 6.0), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, mark_col)
	for i in count:
		var c := Vector2(start + i * step + dot * 0.5, y)
		if i < filled:
			draw_circle(c, dot * 0.5, fill)
		draw_arc(c, dot * 0.5, 0, TAU, 20, ink, 1.6, true)
