extends Control
## Drawn deduction marks: a red-pencil cross for a ruled-out square, a violet tick for
## a confirmed one, a dot for a case-file tab, and the strike line on a used clue.
## Drawn with lines, never font glyphs, so the shape carries the state (not colour alone).

const BLANK := 0
const RULED := 1
const CONFIRMED := 2
const DERIVED := 3
const DOT_DONE := 4
const DOT_OPEN := 5
const STRIKE := 6

const RED_PENCIL := Color("#A3352B")
const VIOLET := Color("#4B3A6B")
const MUTED := Color("#5E5A66")

var kind: int = BLANK
var progress: float = 1.0
var ringed: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_kind(k: int) -> void:
	if k != kind:
		kind = k
		queue_redraw()


func set_progress(p: float) -> void:
	progress = clampf(p, 0.0, 1.0)
	queue_redraw()


func set_ringed(on: bool) -> void:
	if on != ringed:
		ringed = on
		queue_redraw()


func _draw() -> void:
	var m := minf(size.x, size.y)
	if m <= 0.0 or kind == BLANK:
		return
	var c := size * 0.5
	var lw := maxf(3.0, m * 0.09)
	match kind:
		RULED, DERIVED:
			var half := m * 0.26
			var w := lw if kind == RULED else maxf(2.0, lw * 0.7)
			draw_line(c + Vector2(-half, -half), c + Vector2(half, half), RED_PENCIL, w, true)
			draw_line(c + Vector2(half, -half), c + Vector2(-half, half), RED_PENCIL, w, true)
		CONFIRMED:
			var pts := PackedVector2Array([
				c + Vector2(-0.30, 0.02) * m,
				c + Vector2(-0.07, 0.24) * m,
				c + Vector2(0.32, -0.25) * m,
			])
			draw_polyline(pts, VIOLET, lw * 1.1, true)
		DOT_DONE:
			draw_circle(c, m * 0.28, VIOLET)
		DOT_OPEN:
			draw_arc(c, m * 0.26, 0.0, TAU, 32, VIOLET, maxf(2.0, m * 0.1), true)
		STRIKE:
			var x0 := 44.0
			var x1 := x0 + maxf(0.0, size.x - x0 - 14.0) * progress
			var y := size.y * 0.5
			draw_line(Vector2(x0, y), Vector2(x1, y), MUTED, 2.5, true)
	if ringed:
		draw_arc(c, m * 0.46, 0.0, TAU, 48, RED_PENCIL, maxf(2.0, m * 0.06), true)
