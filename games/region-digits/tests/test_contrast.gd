extends SceneTree
## Contrast (QA checklist U4, X4): every visible text control in the real scene
## reaches 4.5:1 against the surface behind it (3:1 for text 24 px and larger),
## and 7:1 with the High contrast setting on. The background is the nearest
## opaque StyleBoxFlat / ColorRect / gradient behind the text.
const Display = preload("res://scripts/kit/display.gd")
const NORMAL := 4.5
const LARGE := 3.0
const HIGH := 7.0
const Palette = preload("res://scripts/palette.gd")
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
	_digits_on_wood()
	scene.queue_free()
	await process_frame
	Display.clear_saved()
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Digits are drawn, not set in labels: measure the ink on every veneer, polished (the darker state),
## on its darkest grain as well as on average.
func _digits_on_wood() -> void:
	var picture: Image = (load("res://assets/veneers.jpg") as Texture2D).get_image()
	if picture.is_compressed():
		picture.decompress()
	for wood in 6:
		var at := Vector2i(wood % 3, wood / 3) * 512
		var seen: Array[float] = []
		for y in range(8, 504, 6):
			for x in range(8, 504, 6):
				var c := picture.get_pixel(at.x + x, at.y + y) * Palette.POLISH
				seen.append(Display.ratio(Palette.INK, Color(c, 1.0)))
		seen.sort()
		var low := seen[seen.size() / 100]
		expect(low >= NORMAL, "digits on polished veneer %d: %.1f:1 on the darkest hundredth" % [wood, low])
	expect(Display.ratio(Palette.INK, Palette.BOXWOOD) >= HIGH, "digits on an inlay")
