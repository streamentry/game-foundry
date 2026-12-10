extends Control
## Drawn cleared-boards strip: one mark per practice board, filled disc for
## cleared, ring for not yet, in groups of six. Drawn rather than typed so the
## width never depends on which font supplies the glyphs.

const INK = Color("#19383E")
const DOT := 10.0
const GAP := 3.0
const GROUP_GAP := 9.0
const PER_GROUP := 6

var cleared: Array = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_marks(marks: Array) -> void:
	cleared = marks.duplicate()
	custom_minimum_size = Vector2(strip_width(cleared.size()), DOT + 4.0)
	queue_redraw()

static func strip_width(count: int) -> float:
	if count <= 0:
		return 0.0
	var groups := int(ceil(float(count) / PER_GROUP))
	return count * DOT + (count - groups) * GAP + (groups - 1) * GROUP_GAP

func mark_center(i: int) -> Vector2:
	var group := i / PER_GROUP
	var x := i * DOT + (i - group) * GAP + group * GROUP_GAP + DOT / 2.0
	return Vector2(x, (DOT + 4.0) / 2.0)

func _draw() -> void:
	for i in range(cleared.size()):
		var c := mark_center(i)
		if cleared[i]:
			draw_circle(c, DOT / 2.0, INK)
		else:
			draw_arc(c, DOT / 2.0 - 1.0, 0.0, TAU, 24, INK, 2.0, true)
