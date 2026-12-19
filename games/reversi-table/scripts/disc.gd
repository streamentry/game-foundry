extends Control
## One square's disc and its marks, drawn in code from palette tokens. An Ink disc has a BONE
## outer ring and a centre dimple; a Bone disc is plain. The legal-move dot, the LAMP last-move
## ring, the PERSIMMON hint ring and the corner tick are drawn here too, so no state rests on
## colour alone. The square's Button takes taps; this view ignores the mouse.

const P = preload("res://scripts/palette.gd")
const FLIP_HALF := 0.08

var value: int = 0
var legal: bool = false
var last: bool = false
var hint: bool = false
## Inward direction of a corner cell (zero for every other cell): draws the LAMP tick.
var corner: Vector2 = Vector2.ZERO
var _tw: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)


func set_marks(is_legal: bool, is_last: bool, is_hint: bool) -> void:
	if is_legal == legal and is_last == last and is_hint == hint:
		return
	legal = is_legal
	last = is_last
	hint = is_hint
	queue_redraw()


## Sets the disc at once and cancels any flip in progress.
func snap(v: int) -> void:
	_kill()
	offset_transform_scale = Vector2.ONE
	if v != value:
		value = v
		queue_redraw()


## Squashes the disc to a line, swaps the colour at the midpoint, and springs back.
func flip_to(v: int, half: float) -> void:
	_kill()
	_tw = create_tween()
	_tw.tween_property(self, "offset_transform_scale:x", 0.0, half)
	_tw.tween_callback(_apply.bind(v))
	_tw.tween_property(self, "offset_transform_scale:x", 1.0, half)


func _apply(v: int) -> void:
	value = v
	queue_redraw()


func _kill() -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = null


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 0.0:
		return
	var c := size * 0.5
	var r := s * 0.36
	if corner != Vector2.ZERO:
		_corner_tick(s)
	if value != 0:
		_disc(c, r, s)
	elif legal:
		draw_circle(c, s * 0.08, P.BONE)
		draw_arc(c, s * 0.2, 0.0, TAU, 32, P.BONE, 2.0, true)
	if hint:
		draw_arc(c, s * 0.44, 0.0, TAU, 40, P.BONE, 1.0, true)
		draw_arc(c, s * 0.42, 0.0, TAU, 40, P.PERSIMMON, 4.0, true)
	if last:
		draw_arc(c, r + s * 0.08, 0.0, TAU, 40, P.LAMP, 3.0, true)


func _disc(c: Vector2, r: float, s: float) -> void:
	draw_circle(c + Vector2(0, s * 0.04), r, P.SHADOW)
	if value == 1:
		draw_circle(c, r, P.INK)
		draw_arc(c, r - 1.0, 0.0, TAU, 48, P.BONE, 2.0, true)
		draw_circle(c, r * 0.2, P.INK_DIMPLE)
	else:
		draw_circle(c, r, P.BONE)


func _corner_tick(s: float) -> void:
	var origin := Vector2(0.0 if corner.x > 0.0 else s, 0.0 if corner.y > 0.0 else s)
	var leg := s * 0.24
	var pts := PackedVector2Array([origin, origin + Vector2(corner.x * leg, 0.0), origin + Vector2(0.0, corner.y * leg)])
	draw_colored_polygon(pts, P.LAMP)
