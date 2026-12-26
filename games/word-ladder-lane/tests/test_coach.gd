extends SceneTree
## The first-ladder guide on the real scene: three lines follow the player's own moves (tap a letter,
## turn the wheel, press Climb), they stop after the first win (saved as wheel_coach_done), and an
## old 1.0 settings file (coach_done) still shows the guide once.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const LetterWheel = preload("res://scripts/letter_wheel.gd")
const SETTINGS := "user://settings.json"
const TAP := "Tap the letter you want to change."
const TURN := "Turn the wheel to a new letter."
const CLIMB := "Press Climb."
var MID: String = "One letter a step, up to %s." % load("res://scripts/level_factory.gd").make(0)["goal"]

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
		push_error("FAIL: coach watchdog, the test did not finish")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()


func _write_settings(data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://"))
	var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _settings() -> Dictionary:
	if not FileAccess.file_exists(SETTINGS):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(SETTINGS)) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		return {}
	return parser.data


func _open() -> Node:
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	return app


func _close(app: Node) -> void:
	app.queue_free()
	await process_frame


func _guide_text(line: String) -> bool:
	return line == TAP or line == TURN or line == CLIMB or line == MID


func _run() -> void:
	_clean()
	var app = await _open()
	expect(app.state["level"] == 0, "a fresh launch opens ladder 1")
	expect(app.status_label.text == TAP, "a fresh launch shows the first guide line (got %s)" % app.status_label.text)

	app.select(0)
	expect(app.status_label.text == TURN, "after a letter is chosen the wheel line shows (got %s)" % app.status_label.text)
	app.wheel.choose(LetterWheel.LETTERS.find("W"))
	expect(app.status_label.text == CLIMB, "after a changed letter the Climb line shows (got %s)" % app.status_label.text)
	app.undo_button.pressed.emit()
	expect(app.status_label.text == TAP, "Undo drops the letter being tried and shows the first line again")

	var route: Array = Factory.reference_solution(0)
	for word in route:
		app.qa_climb(word)
	expect(Rules.complete(app.level, app.state["path"]), "ladder 1 is solved through the moves")
	expect(app.status_label.text == "", "the solved ladder shows no guide line (got %s)" % app.status_label.text)
	expect(app.coach_done, "the first win finishes the guide")
	expect(_settings().get("wheel_coach_done", false) == true, "wheel_coach_done is saved to settings")
	await _close(app)

	# Reopened after the win: no guide, even after Start again.
	app = await _open()
	expect(app.coach_done, "the guide stays finished after reopening")
	expect(not _guide_text(app.status_label.text), "reopened ladder 1 shows no guide line (got %s)" % app.status_label.text)
	app.sheets.restart_button.pressed.emit()
	expect(not _guide_text(app.status_label.text) and app.status_label.text == "", "no guide line after Start again either")
	await _close(app)

	# An old 1.0 settings file (coach_done) still shows the guide once.
	_clean()
	_write_settings({"reduced_motion": true})
	app = await _open()
	expect(app.status_label.text == TAP, "old settings without wheel_coach_done still show the guide")
	expect(app.motion.reduced_motion, "old settings keep reduced motion on")
	await _close(app)

	_clean()
	_write_settings({"coach_done": true})
	app = await _open()
	expect(app.status_label.text == TAP, "a 1.0 coach_done flag does not hide the guide")
	await _close(app)

	# Today's board after the first win shows no guide.
	_clean()
	_write_settings({"reduced_motion": false, "wheel_coach_done": true})
	app = await _open()
	app.sheets.daily_button.pressed.emit()
	await process_frame
	expect(app.status_label.text == "", "Today's board after the first win shows no guide (got %s)" % app.status_label.text)
	await _close(app)

	_clean()
	print("coach checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
