extends SceneTree
## Today's board, Back to my boards, the daily status line and the journey badge line
## on the real scene (QA checklist P2, P3, P4).
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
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
		push_error("daily flow watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _find_button(scene: Node, text: String) -> Button:
	for node in scene.find_children("*", "Button", true, false):
		if str((node as Button).text) == text:
			return node as Button
	return null


func _enter(app: Node, index: int, value: int) -> void:
	app._select(index)
	app._enter(value)


## Press Hint twice per step (nudge, then reveal) until the board is complete.
func _solve_with_hints(app: Node) -> void:
	var presses := 0
	while not Rules.complete(app.level, app.state["entries"]) and presses < 80:
		app.hint_button.pressed.emit()
		app.hint_button.pressed.emit()
		presses += 2


func _run() -> void:
	_clean()
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame

	var button := _find_button(app, "Today's board")
	expect(button != null, "Today's board button exists")
	if button != null:
		expect(button.custom_minimum_size.y >= 44.0, "Today's board is at least 44 pt tall")
		expect(button.accessibility_description == "Plays the same board as everyone today. Does not change your progress.",
			"Today's board has its accessibility description")
	expect(app.daily_label.text.begins_with("A new board is ready today."),
		"daily status line before a solve: " + app.daily_label.text)

	# Solve journey level 1 so the badge line has a real count.
	var answer: Array = Factory.reference_solution(0)
	for i in range(answer.size()):
		_enter(app, i, int(answer[i]))
	expect(Rules.complete(app.level, app.state["entries"]), "journey level 1 is solved")
	expect(Milestones.solved_count() == 1, "journey solve is counted once (%d)" % Milestones.solved_count())
	expect(app.milestone_label.text.contains("9 more boards to the First Ten badge."),
		"badge line after the first solve: " + app.milestone_label.text)

	var journey_level: int = int(app.state["level"])
	var saved_before: Dictionary = Progress.load_saved()
	var index: int = Daily.index_for(Daily.today(), Factory.COUNT)

	# Open today's board.
	button.pressed.emit()
	await process_frame
	expect(app.daily_mode, "Today's board opens the daily session")
	expect(int(app.state["level"]) == index, "daily session loads board %d" % index)
	expect(app.level["name"] == Factory.make(index)["name"], "daily session shows the daily phrase")
	expect(button.text == "Back to my boards", "the same button now reads Back to my boards")
	expect(app.next_button.disabled and app.prev_button.disabled,
		"Next and Previous stay off while today's board is open")

	# Solve it with hints alone.
	_solve_with_hints(app)
	expect(Rules.complete(app.level, app.state["entries"]), "today's board is solved with hints")
	expect(Daily.is_solved(Daily.today()), "the daily solve is recorded")
	expect(app.daily_label.text.contains("Today's board is solved."),
		"daily status line says solved: " + app.daily_label.text)

	# Nothing in the journey changed.
	var saved_after: Dictionary = Progress.load_saved()
	expect(int(saved_after["level"]) == int(saved_before["level"]),
		"daily play does not move the saved journey level")
	expect(int(saved_after["unlocked"]) == int(saved_before["unlocked"]),
		"daily play does not change the unlocked count")
	expect(Milestones.solved_count() == 1, "a daily solve does not add a journey badge count")

	# Return to the journey.
	button.pressed.emit()
	await process_frame
	expect(not app.daily_mode, "Back to my boards leaves the daily session")
	expect(int(app.state["level"]) == journey_level, "Back to my boards returns to the journey level")
	expect(int(app.state["unlocked"]) == int(saved_before["unlocked"]),
		"the journey unlocked count is unchanged after returning")
	expect(button.text == "Today's board", "the button reads Today's board again")
	expect(app.milestone_label.text.contains("9 more boards to the First Ten badge."),
		"badge line still shows after returning: " + app.milestone_label.text)

	app.queue_free()
	await process_frame
	_clean()
	print("daily flow checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
