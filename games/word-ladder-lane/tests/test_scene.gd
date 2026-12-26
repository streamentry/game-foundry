extends SceneTree
## The core loop on the real scene: a fresh start with Next locked, refused words that say why and
## change nothing (unchanged, not in the list, already on the ladder), a legal climb, Undo (a try is
## dropped first), the win, Next, Previous and the save file.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Daily = preload("res://scripts/daily.gd")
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
		push_error("FAIL: scene watchdog, the test did not finish")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()


func _run() -> void:
	_clean()
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var sheets = app.sheets
	var route: Array = Factory.reference_solution(0)   # START, then two steps

	expect(app.state["level"] == 0 and app.state["path"] == [], "a fresh start opens ladder 1 with nothing climbed")
	expect(app.heading.text == "Ladder 1", "the heading names ladder 1 (got %s)" % app.heading.text)
	expect(sheets.next_button.disabled, "Next ladder is locked before ladder 1 is climbed")
	expect(app.status_label.text == "Tap the letter you want to change.", "the first line says what to do")

	# Refused: nothing chosen, then a chosen letter left unchanged.
	app.climb_button.pressed.emit()
	expect(app.status_label.text == "Tap the letter you want to change." and app.state["path"].is_empty(),
		"Climb with no letter chosen changes nothing and says what to do")
	app.select(0)
	app.climb_button.pressed.emit()
	expect(app.status_label.text == "Turn the wheel to a new letter.", "an unchanged letter is refused with a reason (got %s)" % app.status_label.text)
	expect(app.state["path"].is_empty(), "an unchanged letter leaves the ladder as it was")

	# Refused: a made-up word is not in the list.
	var odd: String = str(app.level["start"]).substr(0, 3) + "X"
	app.qa_try(odd)
	app.climb_button.pressed.emit()
	expect(app.status_label.text == "%s is not in this game's word list." % odd, "a word outside the list says so (got %s)" % app.status_label.text)
	expect(app.state["path"].is_empty(), "a word outside the list changes nothing")

	# Legal: the first word of the stored route.
	app.qa_climb(route[0])
	expect(app.state["path"] == [route[0]], "a legal word climbs one rung")
	expect(app.status_label.text == "One letter a step, up to %s." % app.level["goal"], "after a step the line names the goal (got %s)" % app.status_label.text)

	# Refused: START is already on the ladder.
	app.qa_try(app.level["start"])
	app.climb_button.pressed.emit()
	expect(app.status_label.text == "%s is already on this ladder." % app.level["start"], "a word already on the ladder says so (got %s)" % app.status_label.text)
	expect(app.state["path"] == [route[0]], "a word already on the ladder changes nothing")

	# Undo: the first press drops the letter being tried, the second takes back the step.
	app.undo_button.pressed.emit()
	expect(app.state["path"] == [route[0]] and app.chosen == -1, "Undo first drops the letter being tried")
	app.undo_button.pressed.emit()
	expect(app.state["path"].is_empty(), "Undo takes back the last step")

	# Solve ladder 1, which saves and unlocks ladder 2.
	for word in route:
		app.qa_climb(word)
	expect(Rules.complete(app.level, app.state["path"]) and app.solved_box.visible, "the win shows the way on")
	expect(not sheets.next_button.disabled, "Next ladder opens after the win")
	expect(FileAccess.file_exists(Progress.FILE_PATH), "the win is written to the save file")
	expect(Progress.load_saved()["path"] == route and int(Progress.load_saved()["unlocked"]) == 2, "the saved climb and unlocked count are right")

	sheets.next_button.pressed.emit()
	await process_frame
	expect(app.state["level"] == 1 and app.state["path"] == [], "Next ladder opens ladder 2 with nothing climbed")
	expect(app.heading.text == "Ladder 2", "the heading moves to ladder 2")
	expect(sheets.next_button.disabled, "Next stays locked on ladder 2 until it is climbed")

	sheets.previous_button.pressed.emit()
	await process_frame
	expect(app.state["level"] == 0 and app.heading.text == "Ladder 1", "Previous returns to ladder 1")
	expect(sheets.previous_button.disabled, "Previous is locked on ladder 1")
	expect(int(Progress.load_saved()["level"]) == 0 and int(Progress.load_saved()["unlocked"]) == 2, "the save follows Previous")

	_clean()
	app.queue_free()
	await process_frame
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
