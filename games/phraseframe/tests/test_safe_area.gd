extends SceneTree
## Pure safe-area inset math: SafeArea.compute(safe, origin, scale, vis).
const SafeArea = preload("res://scripts/safe_area.gd")
const TOL := 0.01

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("PASS " + message)
	else:
		failures += 1
		printerr("FAIL " + message)


func near(a: float, b: float) -> bool:
	return absf(a - b) <= TOL


func _initialize() -> void:
	# Full-screen safe rect: every inset is zero.
	var full_scale := 1179.0 / 414.0
	var full: Dictionary = SafeArea.compute(
		Rect2(0, 0, 1179, 2556), Vector2.ZERO,
		Vector2(full_scale, full_scale), Vector2(414, 2556.0 / full_scale))
	expect(near(full["left"], 0.0) and near(full["top"], 0.0)
		and near(full["right"], 0.0) and near(full["bottom"], 0.0),
		"full-screen safe rect gives zero insets, got %s" % [full])

	# iPhone notch portrait: 1179x2556 px window, 414x896 canvas, notch top
	# 141 px and home indicator 102 px in window pixels.
	var s := 1179.0 / 414.0
	var notch: Dictionary = SafeArea.compute(
		Rect2(0, 141, 1179, 2556 - 141 - 102), Vector2.ZERO,
		Vector2(s, s), Vector2(414, 2556.0 / s))
	expect(near(notch["top"], 141.0 / s), "notch top inset is 141 px / scale, got %s" % notch["top"])
	expect(near(notch["bottom"], 102.0 / s), "home indicator bottom inset is 102 px / scale, got %s" % notch["bottom"])
	expect(near(notch["left"], 0.0) and near(notch["right"], 0.0), "notch portrait has no side insets, got left=%s right=%s" % [notch["left"], notch["right"]])

	# Landscape notch: side insets appear, top and bottom stay zero.
	var land_scale := 2556.0 / 896.0
	var land_vis := Vector2(2556.0 / land_scale, 1179.0 / land_scale)
	var landscape: Dictionary = SafeArea.compute(
		Rect2(141, 0, 2556 - 141 - 141, 1179), Vector2.ZERO,
		Vector2(land_scale, land_scale), land_vis)
	expect(near(landscape["left"], 141.0 / land_scale) and near(landscape["right"], 141.0 / land_scale),
		"landscape notch gives side insets of 141 px / scale, got %s" % [landscape])
	expect(near(landscape["top"], 0.0) and near(landscape["bottom"], 0.0),
		"landscape notch has no top or bottom inset, got %s" % [landscape])

	# Desktop: no platform safe area means the safe rect covers the window.
	var desktop: Dictionary = SafeArea.compute(
		Rect2(0, 0, 1280, 720), Vector2.ZERO, Vector2.ONE, Vector2(1280, 720))
	expect(near(desktop["left"], 0.0) and near(desktop["top"], 0.0)
		and near(desktop["right"], 0.0) and near(desktop["bottom"], 0.0),
		"desktop safe rect equal to window gives zero insets, got %s" % [desktop])

	# Zero scale: no division by zero, all zero.
	var zero: Dictionary = SafeArea.compute(
		Rect2(0, 141, 1179, 2313), Vector2.ZERO, Vector2.ZERO, Vector2(414, 896))
	expect(near(zero["left"], 0.0) and near(zero["top"], 0.0)
		and near(zero["right"], 0.0) and near(zero["bottom"], 0.0),
		"zero scale gives zero insets, got %s" % [zero])

	# Safe rect larger than the window on every side: insets never negative.
	var big: Dictionary = SafeArea.compute(
		Rect2(-200, -300, 1579, 3156), Vector2.ZERO,
		Vector2(s, s), Vector2(414, 2556.0 / s))
	var all_non_negative := true
	for key in big.keys():
		if float(big[key]) < 0.0:
			all_non_negative = false
	expect(all_non_negative, "insets never negative when safe rect exceeds window, got %s" % [big])
	expect(near(big["top"], 0.0) and near(big["bottom"], 0.0)
		and near(big["left"], 0.0) and near(big["right"], 0.0),
		"safe rect larger than window gives zero insets, got %s" % [big])

	print("safe area checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
