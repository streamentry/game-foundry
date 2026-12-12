extends SceneTree
## "Shore cleared" seal (idea 4) on the real scene. It shows on a solved board and settles at
## rest (-6 degrees, full size, opaque) inside the board area, below 30% of its area, and lets
## taps through. Undo and Restart hide it, solving again shows it, and with reduced motion a
## solve shows it at rest at once.
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const SETTINGS_PATH := "user://settings.json"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("shore stamp watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	DailyBoard.clear_all()
	HintLog.clear_all()
	for path in [Progress.FILE_PATH, SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


## Taps the two ends of every target word, which solves the board.
func _solve(scene: Node) -> void:
	var words: Array = scene.level["words"]
	for word in range(words.size()):
		var ends: Array = scene.word_ends[word]
		scene._tap(int(ends[0]))
		scene._tap(int(ends[1]))


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(6)

	var area: Control = scene.board_area
	var stamp = scene.stamp
	expect(stamp != null and not stamp.visible, "the seal is hidden on an open board")
	expect(stamp.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the seal lets taps through")
	expect(stamp.accessibility_name == "Shore cleared", "the seal has the accessible name 'Shore cleared'")

	# Solve: the seal turns in, then settles at rest.
	_solve(scene)
	await create_timer(0.6).timeout
	expect(scene.state["entries"].all(func(v: Variant) -> bool: return int(v) == 1), "the board is solved")
	expect(stamp.visible, "the seal shows on a solved board")
	expect(absf(stamp.rotation_degrees - (-6.0)) < 0.5, "the seal rests at -6 degrees (%.2f)" % stamp.rotation_degrees)
	expect(absf(stamp.scale.x - 1.0) < 0.01 and absf(stamp.scale.y - 1.0) < 0.01, "the seal rests at scale 1")
	expect(absf(stamp.modulate.a - 1.0) < 0.01, "the seal rests fully opaque")
	var rect := Rect2(stamp.position, stamp.size)
	var bounds := Rect2(Vector2.ZERO, area.size)
	expect(bounds.encloses(rect), "the seal sits inside the board area")
	expect(rect.get_area() < 0.3 * bounds.get_area(), "the seal covers less than 30%% of the board (%.1f%%)" %
		(100.0 * rect.get_area() / bounds.get_area()))

	# Undo hides it; solving again shows it; Restart hides it.
	scene._undo()
	await _settle(2)
	expect(not stamp.visible, "Undo hides the seal")
	var last: int = scene.level["words"].size() - 1
	var ends: Array = scene.word_ends[last]
	scene._tap(int(ends[0]))
	scene._tap(int(ends[1]))
	await _settle(2)
	expect(stamp.visible, "solving again shows the seal")
	scene._restart()
	await _settle(2)
	expect(not stamp.visible, "Restart hides the seal")

	# Reduced motion: a solve shows the seal at rest with no wait.
	scene._set_reduced_motion(true)
	_solve(scene)
	expect(stamp.visible, "reduced motion shows the seal at once")
	expect(absf(stamp.rotation_degrees - (-6.0)) < 0.01, "reduced motion: the seal is at -6 degrees at once")
	expect(absf(stamp.scale.x - 1.0) < 0.001 and absf(stamp.modulate.a - 1.0) < 0.001,
		"reduced motion: the seal is at rest scale and opacity at once")

	scene.queue_free()
	await process_frame
	_clean()
	print("shore stamp checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
