extends SceneTree
## Contrast (QA checklist U4, X4): every visible text control in the real scene
## reaches 4.5:1 against the surface behind it (3:1 for text 24 px and larger),
## and 7:1 with the High contrast setting on. The background is the nearest
## opaque StyleBoxFlat / ColorRect / gradient behind the text.
const Display = preload("res://scripts/display.gd")
const NORMAL := 4.5
const LARGE := 3.0
const HIGH := 7.0
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(20.0)
	watchdog.timeout.connect(func() -> void:
		push_error("contrast test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(6):
		await process_frame
	var low := Display.contrast_failures(scene, NORMAL, LARGE)
	expect(low.is_empty(), "text contrast >= %.1f:1 (large %.1f:1); low: %s" % [NORMAL, LARGE, "; ".join(low)])
	# Disabled controls are exempt from the text check above, but a disabled link must still be legible.
	var dim_low: Array[String] = []
	for node in scene.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if not button.is_visible_in_tree() or not button.disabled or button.text.strip_edges().is_empty():
			continue
		if Display.ratio(button.get_theme_color(&"font_disabled_color"), Display.background(button)) < 3.0:
			dim_low.append(button.text)
	expect(dim_low.is_empty(), "disabled buttons keep >= 3:1 text contrast; low: %s" % ", ".join(dim_low))
	Display.set_high_contrast(true)
	Display.apply(scene)
	await process_frame
	var high := Display.contrast_failures(scene, HIGH, HIGH)
	expect(high.is_empty(), "High contrast reaches %.1f:1; low: %s" % [HIGH, "; ".join(high)])
	Display.set_high_contrast(false)
	Display.apply(scene)
	await process_frame
	var restored := Display.contrast_failures(scene, NORMAL, LARGE)
	expect(restored.size() == low.size(), "turning High contrast off restores the design colours")
	scene.queue_free()
	await process_frame
	Display.clear_saved()
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
