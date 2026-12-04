extends SceneTree
## First-board coach: the pure step table, then the real scene. The card follows real
## actions on the first board, can be dismissed, stays finished across sessions, and
## leaves for Today's board.
const Coach = preload("res://scripts/coach.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/display.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Milestones = preload("res://scripts/milestones.gd")
const SCENE := "res://scenes/main.tscn"
const SAVED_FILES := [
	"user://coach.json", "user://nonogram_canvas_v1.json", "user://nonogram_canvas_v1.json.tmp",
	"user://settings.json", "user://milestones.json", "user://daily.json", "user://daily_board.json",
	"user://daily_board.json.tmp", "user://hints.json", "user://display.json", "user://feedback.json",
]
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
		push_error("coach test watchdog")
		quit(1))
	call_deferred("_run")


## Forgets cached saves in this process too, then deletes every file the scene can write.
func _clean() -> void:
	Display.clear_saved()
	Milestones.clear_all()
	Daily.clear_all()
	HintLog.clear_all()
	DailyBoard.clear_all()
	for path in SAVED_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _open():
	var app = load(SCENE).instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	return app


func _close(app) -> void:
	app.queue_free()
	await process_frame


func _check_table() -> void:
	var table := {
		Coach.FILL: {"filled": Coach.CROSS, "crossed": Coach.MATCH, "solved": Coach.DONE,
			"dismissed": Coach.DONE, "left": Coach.DONE, "x": Coach.FILL},
		Coach.CROSS: {"filled": Coach.CROSS, "crossed": Coach.MATCH, "solved": Coach.DONE,
			"dismissed": Coach.DONE, "left": Coach.DONE, "x": Coach.CROSS},
		Coach.MATCH: {"filled": Coach.MATCH, "crossed": Coach.MATCH, "solved": Coach.DONE,
			"dismissed": Coach.DONE, "left": Coach.DONE, "x": Coach.MATCH},
		Coach.DONE: {"filled": Coach.DONE, "crossed": Coach.DONE, "solved": Coach.DONE,
			"dismissed": Coach.DONE, "left": Coach.DONE, "x": Coach.DONE},
	}
	for step in table:
		for event in table[step]:
			expect(Coach.step_after(step, event) == table[step][event],
				"step %d after \"%s\" is %d" % [step, event, table[step][event]])
	expect(Coach.text(Coach.DONE) == "", "finished coach has no text")
	for step in [Coach.FILL, Coach.CROSS, Coach.MATCH]:
		expect(Coach.text(step).begins_with("Step %d of 3" % (step + 1)), "step %d names its place" % step)


func _run() -> void:
	_check_table()

	# Fill, cross and solve the first board through the real controls.
	_clean()
	var app = await _open()
	expect(app.coach_card.visible, "coach card shows on a fresh first board")
	expect(app.coach_label.text == Coach.text(Coach.FILL), "card starts at step 1")
	expect(app.coach_label.get_theme_font_size("font_size") >= 16, "coach text is at least 16 px")
	expect(app.coach_button.custom_minimum_size.y >= 48.0, "Got it is at least 48 px tall")
	app._tap(0)
	expect(app.coach_label.text == Coach.text(Coach.CROSS), "a fill moves the coach to step 2")
	app._tap(0)
	expect(app.coach_label.text == Coach.text(Coach.MATCH), "a cross moves the coach to step 3")
	expect(app.coach_card.visible, "card stays up while steps remain")
	var answer: Array = Factory.reference_solution(0)
	for i in range(answer.size()):
		app._set_entry(i, int(answer[i]))
	expect(Rules.complete(app.level, app.state["entries"]), "reference solution completes the first board")
	expect(not app.coach_card.visible, "solving the first board hides the coach")
	expect(Coach.load_done(), "solving the first board saves the coach as done")
	await _close(app)
	app = await _open()
	expect(not app.coach_card.visible, "a finished coach stays hidden in a new session")
	await _close(app)

	# Got it dismisses the card and saves that.
	_clean()
	app = await _open()
	expect(app.coach_card.visible, "coach shows again after a clean start")
	app.coach_button.pressed.emit()
	expect(not app.coach_card.visible, "Got it hides the card")
	expect(Coach.load_done(), "Got it is saved")
	await _close(app)

	# Leaving the first board for Today's board finishes the coach.
	_clean()
	app = await _open()
	app._daily_pressed()
	expect(not app.coach_card.visible, "Today's board hides the coach")
	expect(Coach.load_done(), "leaving the first board for Today's board finishes the coach")
	app._daily_pressed()
	expect(not app.coach_card.visible, "the coach stays hidden after returning from Today's board")
	await _close(app)

	_clean()
	print("coach checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
