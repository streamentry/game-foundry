extends SceneTree
const TwinRings = preload("res://twin_rings.gd")

var failures := 0

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", reason)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var rings = TwinRings.new()
	rings.size = Vector2(400, 96)
	root.add_child(rings)
	await process_frame

	check(rings.mouse_filter == Control.MOUSE_FILTER_IGNORE, "mouse_filter should be IGNORE")
	check(rings.custom_minimum_size == Vector2(0, 96), "custom_minimum_size should be 96 tall")

	rings.set_state([14, 26], [false, false], 0, false)
	rings.set_state([14, 26], [true, false], 0, true)
	check(rings.tweens.size() == 1, "solving ring 0 with animation should create one tween, got %d" % rings.tweens.size())
	await create_timer(0.4).timeout
	check(rings.pulse[0] == 0.0, "pulse[0] should end at exactly 0.0, got %s" % str(rings.pulse[0]))
	check(rings.scale == Vector2.ONE, "scale should stay ONE")

	rings.reduced_motion = true
	rings.set_state([14, 26], [true, true], 0, true)
	check(rings.tweens.is_empty(), "reduced motion should create no tween")
	check(rings.pulse[1] == 0.0, "reduced motion pulse[1] should stay 0.0")

	rings.queue_free()
	print("Twin Target rings failures: ", failures)
	quit(1 if failures else 0)
