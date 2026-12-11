extends Control

const INK := Color("#193B3E")
const TERRACOTTA := Color("#A64B26")
const PALE_CARD := Color("#FFFAF0")
const FONT_SIZE := 28
const PULSE_TIME := 0.22
const INNER := 0.56

var targets: Array = [0, 0]
var solved: Array = [false, false]
var active: int = 0
var reduced_motion: bool = false
var pulse: Array = [0.0, 0.0]
var tweens: Array = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 96)


func set_state(new_targets: Array, new_solved: Array, new_active: int, animate: bool) -> void:
	targets = [int(new_targets[0]), int(new_targets[1])]
	for k in range(2):
		var was_solved: bool = solved[k]
		var now_solved: bool = bool(new_solved[k])
		solved[k] = now_solved
		if not was_solved and now_solved:
			_stop_pulse(k)
			if animate and not reduced_motion:
				_start_pulse(k)
			else:
				pulse[k] = 0.0
		elif not now_solved:
			_stop_pulse(k)
			pulse[k] = 0.0
	active = new_active
	queue_redraw()


func _start_pulse(k: int) -> void:
	pulse[k] = 1.0
	var tween := create_tween()
	tween.set_meta("ring", k)
	tween.tween_method(_set_pulse.bind(k), 1.0, 0.0, PULSE_TIME).set_ease(Tween.EASE_OUT)
	tween.finished.connect(_on_pulse_finished.bind(k))
	tweens.append(tween)


func _stop_pulse(k: int) -> void:
	for i in range(tweens.size() - 1, -1, -1):
		var tween: Tween = tweens[i]
		if int(tween.get_meta("ring", -1)) == k:
			tween.kill()
			tweens.remove_at(i)


func _set_pulse(value: float, k: int) -> void:
	pulse[k] = value
	queue_redraw()


func _on_pulse_finished(k: int) -> void:
	pulse[k] = 0.0
	for i in range(tweens.size() - 1, -1, -1):
		var tween: Tween = tweens[i]
		if int(tween.get_meta("ring", -1)) == k:
			tweens.remove_at(i)
	queue_redraw()


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var font := get_theme_default_font()
	var base_r := minf(size.y * 0.4, size.x * 0.2)
	var centers: Array = []
	var radii: Array = []
	for k in range(2):
		var center := Vector2(size.x * (0.25 if k == 0 else 0.75), size.y * 0.5)
		var r := base_r * (1.0 + 0.12 * float(pulse[k]))
		centers.append(center)
		radii.append(r)
		draw_arc(center, r, 0.0, TAU, 56, INK, 3.0, true)
		draw_arc(center, r * 0.78, 0.0, TAU, 48, INK, 3.0, true)
		if k == active:
			draw_arc(center, r * 1.14, 0.0, TAU, 56, INK, 5.0, true)
		# Solid centre disc so the number never sits on a ring line.
		draw_circle(center, INNER * r, TERRACOTTA if solved[k] else PALE_CARD)
		draw_arc(center, INNER * r, 0.0, TAU, 40, INK, 3.0, true)
		if solved[k]:
			_draw_check(center, r)
		var label := str(targets[k])
		var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
		var baseline_y := center.y + (font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) * 0.5
		var text_pos := Vector2(center.x - label_size.x * 0.5, baseline_y)
		var text_color: Color = PALE_CARD if solved[k] else INK
		draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, text_color)
	if solved[0] and solved[1]:
		var r0: float = radii[0]
		var r1: float = radii[1]
		draw_line(centers[0] + Vector2(r0, 0.0), centers[1] - Vector2(r1, 0.0), INK, 3.0, true)


func _draw_check(center: Vector2, r: float) -> void:
	var anchor := center + Vector2(r * 0.72, r * 0.62)
	var points := PackedVector2Array([
		anchor + Vector2(-r * 0.14, 0.0),
		anchor + Vector2(-r * 0.03, r * 0.12),
		anchor + Vector2(r * 0.16, -r * 0.12),
	])
	draw_polyline(points, INK, 4.0, true)
