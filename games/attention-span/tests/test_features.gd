extends SceneTree
## Headless checks for the screen features added in the 2026-11-30 run: the reset
## notice, Today's board and the high-contrast switch. Run with:
##   godot --headless --path games/attention-span --script res://tests/test_features.gd
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Palette = preload("res://scripts/palette.gd")
const Main = preload("res://scripts/main.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _write_raw(text: String) -> void:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _app() -> Node:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app: Node = packed.instantiate()
	root.add_child(app)
	return app


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("Feature test watchdog: scene did not finish")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	# Reset notice: an unreadable save shows one calm sentence, and the next move clears it.
	_cleanup()
	_write_raw("{broken")
	var reset_app: Node = _app()
	await process_frame
	expect(reset_app.status_label.text == Main.RESET_NOTICE, "an unreadable save shows the reset notice")
	expect(int(reset_app.best) == 0, "a reset save starts with a best of 0")
	reset_app.queue_free()
	await process_frame

	# Relaunch after the reset: the file was rewritten, so no notice appears again.
	var relaunch: Node = _app()
	await process_frame
	expect(relaunch.notice == "", "no notice after the reset has been written back")
	relaunch.qa_reset(20261130)
	relaunch._move("left")
	relaunch._move("right")
	expect(relaunch.notice == "", "a move leaves no notice")
	relaunch.queue_free()
	await process_frame

	# Today's board: same date gives the same board, and the notice explains it.
	_cleanup()
	var today_app: Node = _app()
	await process_frame
	today_app._confirm_today()
	var date: Dictionary = Time.get_date_dict_from_system()
	var expected: Dictionary = Rules.new_game(Rules.daily_seed(int(date["year"]), int(date["month"]), int(date["day"])), {"pace": today_app.pace})
	expect(JSON.stringify(today_app.state) == JSON.stringify(expected), "Today's board is the seeded board for this date")
	expect(today_app.status_label.text == Main.DAILY_NOTICE, "Today's board shows its notice")
	var first_board: String = JSON.stringify(today_app.state["board"])
	today_app._new_run_now()
	today_app._confirm_today()
	expect(JSON.stringify(today_app.state["board"]) == first_board, "starting Today's board twice gives the same board")
	expect(today_app.history.is_empty(), "Today's board clears Undo history")
	var saved: Dictionary = Progress.load_saved()
	expect(JSON.stringify(saved["game"]) == JSON.stringify(today_app.state), "Today's board is saved as the current run")
	expect(today_app.restart_dialog.get_ok_button().text == "New run", "the Restart dialog keeps New run as its confirm button")
	expect(today_app.restart_dialog.get_cancel_button() != null, "the Restart dialog can be cancelled")
	today_app.queue_free()
	await process_frame

	# High contrast: a saved switch that swaps the palette and rebuilds the screen.
	_cleanup()
	var contrast_app: Node = _app()
	await process_frame
	expect(contrast_app.pal == Palette.STANDARD, "the standard palette is the default")
	expect(contrast_app.contrast_check != null and not contrast_app.contrast_check.button_pressed, "High contrast starts off")
	contrast_app._on_contrast_toggled(true)
	await process_frame
	expect(contrast_app.pal == Palette.HIGH_CONTRAST, "turning High contrast on switches to the high-contrast palette")
	expect(bool(Progress.load_saved()["high_contrast"]), "High contrast on is saved")
	expect(contrast_app.board_view.palette == Palette.HIGH_CONTRAST, "the board uses the high-contrast palette after the rebuild")
	expect(contrast_app.contrast_check.button_pressed, "the High contrast control stays on after the rebuild")
	contrast_app._on_contrast_toggled(false)
	await process_frame
	expect(contrast_app.pal == Palette.STANDARD and not bool(Progress.load_saved()["high_contrast"]), "turning it off restores the standard palette and saves that")
	contrast_app.queue_free()
	await process_frame
	_cleanup()

	print("Features: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
