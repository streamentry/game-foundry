extends RefCounted
## Builds touch swipes as real InputEvents, for QA and the debug autoplay.
## Positions passed in are canvas units; they are converted to window pixels.

const SWIPE_LENGTH: float = 140.0


static func direction_vector(dir: String) -> Vector2:
	match dir:
		"up":
			return Vector2(0, -1)
		"down":
			return Vector2(0, 1)
		"left":
			return Vector2(-1, 0)
		_:
			return Vector2(1, 0)


## A press at (center - half a swipe), drag across the swipe, release. When emulate
## is true, each step also carries the emulated mouse event a phone sends with touch.
static func swipe_events(center: Vector2, dir: String, to_window: Transform2D, steps: int, emulate: bool) -> Array:
	var delta: Vector2 = direction_vector(dir) * SWIPE_LENGTH
	var start: Vector2 = to_window * (center - delta * 0.5)
	var step: Vector2 = to_window.basis_xform(delta) / float(steps)
	var out: Array = []
	out.append(_touch(true, start))
	if emulate:
		out.append(_mouse(true, start, Vector2.ZERO))
	for i in range(1, steps + 1):
		var at: Vector2 = start + step * float(i)
		out.append(_drag(at, step))
		if emulate:
			out.append(_mouse_motion(at, step))
	out.append(_touch(false, start + step * float(steps)))
	if emulate:
		out.append(_mouse(false, start + step * float(steps), Vector2.ZERO))
	return out


static func _touch(pressed: bool, at: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressed
	ev.position = at
	return ev


static func _drag(at: Vector2, rel: Vector2) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = at
	ev.relative = rel
	return ev


static func _mouse(pressed: bool, at: Vector2, rel: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.device = InputEvent.DEVICE_ID_EMULATION
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	return ev


static func _mouse_motion(at: Vector2, rel: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.device = InputEvent.DEVICE_ID_EMULATION
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	ev.position = at
	ev.global_position = at
	ev.relative = rel
	return ev
