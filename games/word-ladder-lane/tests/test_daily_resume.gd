extends SceneTree
## Today's board survives closing the app (QA checklist G7), on the real scene: moves made on Today's
## board are kept when the app is closed and reopened, the journey save never changes, Back to my boards
## leaves today's board closed, and a saved board from another date is ignored.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var watchdog := create_timer(55.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: daily resume watchdog, the test did not finish")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()


## A fresh instance of the real main scene, as if the app had just been opened.
func _open() -> Node:
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	return app


func _close(app) -> void:
	app.queue_free()
	await process_frame


func _is_daily(app) -> bool:
	return not app.journey_state.is_empty()


func _run() -> void:
	_clean()
	var daily_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
	var answer: Array = Factory.reference_solution(daily_index)

	# First session: enter Today's board and make two real moves.
	var app = await _open()
	var journey_level: int = int(app.state["level"])
	var journey_unlocked: int = int(app.state["unlocked"])
	var journey_path: Array = app.state["path"].duplicate()
	app.sheets.daily_button.pressed.emit()
	expect(_is_daily(app), "Today's board is open after pressing the button")
	expect(DailyBoard.was_open(Daily.today()), "entering Today's board saves it as open before any move")
	for i in range(2):
		app.qa_climb(answer[i])
	var daily_path: Array = app.state["path"].duplicate()
	expect(daily_path == answer.slice(0, 2), "the two moves are on Today's board")
	await _close(app)

	# Reopen: the app comes back to Today's board with the same climb.
	app = await _open()
	expect(_is_daily(app), "reopening the app returns to Today's board")
	expect(int(app.state["level"]) == daily_index, "reopened on today's board index")
	expect(app.state["path"] == daily_path, "reopened with the same climb")
	expect(app.sheets.daily_button.text == "Back to my boards", "the button reads Back to my boards after reopening")
	var saved: Dictionary = Progress.load_saved()
	expect(int(saved["level"]) == journey_level, "journey level is unchanged by Today's board")
	expect(int(saved["unlocked"]) == journey_unlocked, "journey unlocked count is unchanged by Today's board")
	expect(saved["path"] == journey_path, "journey climb is unchanged by Today's board")

	# Back to my boards: the journey opens and today's board stays closed.
	app.sheets.daily_button.pressed.emit()
	expect(not _is_daily(app), "Back to my boards leaves Today's board")
	expect(int(app.state["level"]) == journey_level, "Back to my boards returns to the journey level")
	expect(not DailyBoard.was_open(Daily.today()), "leaving Today's board saves it as closed")
	await _close(app)

	app = await _open()
	expect(not _is_daily(app), "a closed Today's board does not reopen on start")
	expect(int(app.state["level"]) == journey_level, "the app opens the journey after leaving")

	# Today's board again: the same climb comes back.
	app.sheets.daily_button.pressed.emit()
	expect(app.state["path"] == daily_path, "Today's board resumes the same climb")
	app.sheets.daily_button.pressed.emit()
	await process_frame

	# A saved board from another date is ignored, on start and on Today's board.
	DailyBoard.save("2000-01-01", true, {"version": Progress.VERSION, "level": daily_index,
		"unlocked": journey_unlocked, "path": [answer[0]]})
	await _close(app)
	app = await _open()
	expect(not _is_daily(app), "another date's open board does not reopen on start")
	app.sheets.daily_button.pressed.emit()
	expect(app.state["path"] == [], "another date's climb is ignored on Today's board")
	expect(int(app.state["level"]) == daily_index, "Today's board still opens on today's ladder")

	await _close(app)
	_clean()
	print("daily resume checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
