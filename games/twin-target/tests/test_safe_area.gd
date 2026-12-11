extends SceneTree

const SAFE := preload("res://safe_area.gd")
const SAVE := "user://twin_target_v1.cfg"

var failures := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", reason)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	# iPhone-like window: 1179 px wide, scaled to a 414 pt canvas.
	var s := 1179.0 / 414.0
	# Safe rect starts 141 px down (status bar / Dynamic Island) and ends 141 px above the
	# bottom edge (home indicator), so top and bottom insets are both positive.
	var i: Dictionary = SAFE.compute(Rect2(0, 141, 1179, 2274), Vector2.ZERO, Vector2(s, s), Vector2(414, 2556.0 / s))
	check(float(i["top"]) > 40.0, "top inset %s should exceed 40" % str(i["top"]))
	check(float(i["bottom"]) > 10.0, "bottom inset %s should exceed 10" % str(i["bottom"]))
	check(is_equal_approx(float(i["left"]), 0.0), "left inset should be 0, got %s" % str(i["left"]))
	check(is_equal_approx(float(i["right"]), 0.0), "right inset should be 0, got %s" % str(i["right"]))

	var z: Dictionary = SAFE.compute(Rect2(), Vector2.ZERO, Vector2(s, s), Vector2(414, 896))
	check(float(z["left"]) == 0.0 and float(z["top"]) == 0.0 and float(z["right"]) == 0.0 and float(z["bottom"]) == 0.0, "zero-sized safe rect should give all zero insets")

	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var margins := 0
	for c in game.get_children():
		if c is MarginContainer:
			margins += 1
			check(c.offset_left == 0.0 and c.offset_top == 0.0 and c.offset_right == 0.0 and c.offset_bottom == 0.0, "headless margin offsets should be 0")
	check(margins == 1, "scene should have exactly one MarginContainer, found %d" % margins)
	game.queue_free()
	await process_frame
	print("Twin Target safe area failures: ", failures)
	quit(1 if failures else 0)
