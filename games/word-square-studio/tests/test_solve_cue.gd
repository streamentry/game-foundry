extends SceneTree
## Solve cue is not colour-only (QA checklist A2). When a board is solved through the
## player controls, the diagonal tiles get a gold fill AND a heavier border than the
## other filled tiles, and the status line says "Square complete."
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(15.0)
	watchdog.timeout.connect(func() -> void:
		push_error("Solve cue test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	DailyBoard.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame

	for word_id in Factory.reference_solution(0):
		app._choose(int(word_id))
	await process_frame
	var size: int = int(app.level["size"])
	var diagonal_ok := true
	var other_ok := true
	var diagonal_fill: Color = Color()
	var other_fill: Color = Color()
	for r in size:
		for c in size:
			var box: StyleBoxFlat = app.tiles[r * size + c].get_theme_stylebox("panel")
			if r == c:
				diagonal_fill = box.bg_color
				diagonal_ok = diagonal_ok and box.border_width_left == 4
			else:
				other_fill = box.bg_color
				other_ok = other_ok and box.border_width_left == 2
	expect(diagonal_ok, "solved diagonal tiles carry a 4 px border, not only a gold fill")
	expect(other_ok, "other filled tiles keep the thinner 2 px border")
	expect(diagonal_fill != other_fill, "solved diagonal fill differs from the other tiles")
	expect(str(app.status_label.text).contains("Square complete"), "status line names the solved square in words")

	app.queue_free()
	await process_frame
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	print("Solve cue: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
