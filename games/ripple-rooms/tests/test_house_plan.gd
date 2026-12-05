extends SceneTree
## House plan (journey progress line under the chapter line) on the real scene: the fresh
## save, a mid-journey save, and that today's board hides the line and brings it back.
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Daily = preload("res://scripts/daily.gd")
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
		push_error("house plan watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in range(frames):
		await process_frame


func _cleanup() -> void:
	DailyBoard.clear_all()
	Daily.clear_all()
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _run() -> void:
	_cleanup()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	scene.motion.reduced_motion = true
	await _settle(4)

	expect(scene.house_label.text.begins_with("House plan: 0 of 10"),
		"fresh save shows the house plan from zero: %s" % scene.house_label.text)
	expect(scene.house_label.visible, "house plan is shown on a journey board")

	scene.state["unlocked"] = 14
	scene._refresh()
	expect(scene.house_label.text.contains("Morning Kitchen: 3 of 10"),
		"house plan follows the saved progress: %s" % scene.house_label.text)

	scene._toggle_daily()
	await _settle(2)
	expect(not scene.house_label.visible, "house plan is hidden while today's board is open")

	scene._toggle_daily()
	await _settle(2)
	expect(scene.house_label.visible, "house plan returns with the journey")
	expect(scene.house_label.text.contains("Morning Kitchen: 3 of 10"),
		"house plan text returns with the journey: %s" % scene.house_label.text)

	scene.queue_free()
	await _settle(2)
	_cleanup()
	print("house plan checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
