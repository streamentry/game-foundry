extends Control

const INK = Color("#19383E")
const PEACH = Color("#F3C99A")
const HOLD_SECONDS := 0.25
const FADE_SECONDS := 0.45

var points: PackedVector2Array = PackedVector2Array()
var tween: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_route(pts: PackedVector2Array, reduced: bool) -> void:
	_stop()
	points = pts
	modulate.a = 1.0
	queue_redraw()
	if reduced or points.size() < 2:
		return
	tween = create_tween()
	tween.tween_interval(HOLD_SECONDS)
	tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(_finish)

func clear_route() -> void:
	_stop()
	points = PackedVector2Array()
	modulate.a = 1.0
	queue_redraw()

func _stop() -> void:
	if tween != null and tween.is_valid():
		tween.kill()
	tween = null

func _finish() -> void:
	modulate.a = 0.0
	points = PackedVector2Array()
	queue_redraw()

func _draw() -> void:
	if points.size() < 2:
		return
	draw_polyline(points, INK, 10.0, true)
	draw_polyline(points, PEACH, 6.0, true)
	draw_circle(points[0], 5.0, INK)
	draw_circle(points[points.size() - 1], 5.0, INK)
	draw_circle(points[0], 3.0, PEACH)
	draw_circle(points[points.size() - 1], 3.0, PEACH)
