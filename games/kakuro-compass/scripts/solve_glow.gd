extends RefCounted
## Solved-board light sweep (A6). Each clue tile, with the open squares of its runs,
## brightens to the brass accent once, in reading order, then settles back to its rest
## look. The compass watermark settles with it. Visual only: the game state is final
## before this runs, and every tween ends at its exact rest value.
##
## Timing: the whole sweep is at most TOTAL_S. Each element gets one smooth ramp up and
## back down (never a repeated flash), and an open square belongs to one group only, so
## it pulses once. With reduced motion nothing is animated and no tween is created.

const Feedback = preload("res://scripts/feedback.gd")

const TOTAL_S := 0.6
const RISE_S := 0.11
const FALL_S := 0.19
const MAX_STEP_S := 0.03
const PEAK_ALPHA := 0.7
const COMPASS_PEAK := 1.04
## Test hook: tweens created by this helper since launch.
static var tweens_made := 0


## `groups`: Array of Arrays of Control, one group per clue (its clue tile first). Each
## square must appear in one group only. `compass` may be null.
static func play(host: Control, groups: Array, accent: Color, compass: Control, reduced: bool) -> void:
	Feedback.play("chime", host)
	if reduced or not host.is_inside_tree() or groups.is_empty():
		return
	var count: int = groups.size()
	var room: float = TOTAL_S - RISE_S - FALL_S
	var step: float = 0.0 if count < 2 else minf(MAX_STEP_S, room / float(count - 1))
	for i in count:
		for control in groups[i]:
			_pulse(host, control as Control, accent, i * step)
	if compass != null and compass.is_inside_tree():
		_settle(host, compass)


static func _pulse(host: Node, control: Control, accent: Color, delay: float) -> void:
	if control == null or not control.is_inside_tree():
		return
	var veil := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = accent
	box.set_corner_radius_all(7)
	veil.add_theme_stylebox_override("panel", box)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.modulate.a = 0.0
	control.add_child(veil)
	var tw := host.create_tween()
	tweens_made += 1
	tw.tween_interval(delay)
	tw.tween_property(veil, "modulate:a", PEAK_ALPHA, RISE_S) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(veil, "modulate:a", 0.0, FALL_S) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(veil.queue_free)


static func _settle(host: Node, compass: Control) -> void:
	compass.offset_transform_enabled = true
	compass.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	var tw := host.create_tween()
	tweens_made += 1
	tw.tween_property(compass, "offset_transform_scale", Vector2.ONE * COMPASS_PEAK, RISE_S + 0.04) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(compass, "offset_transform_scale", Vector2.ONE, FALL_S + 0.06) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_rest.bind(compass))


static func _rest(compass: Control) -> void:
	if is_instance_valid(compass):
		compass.offset_transform_scale = Vector2.ONE
