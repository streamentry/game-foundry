extends SceneTree
## Today's board on the real scene (QA checklist P2, P3, P4): the Menu button is at least 44 pt tall and
## plays today's shared board; the journey's position, unlocked boards and save do not move; a daily solve
## is recorded without touching the journey or badges; Back to my boards returns to the journey; a journey
## solve feeds the badge line.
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
		push_error("FAIL: daily flow watchdog, the test did not finish")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()


## Solves the board by pressing Hint twice (nudge, then reveal) and Climb, one step at a time.
func _solve_by_hints(app) -> void:
	var steps := 0
	while not Rules.complete(app.level, app.state["path"]) and steps < 40:
		app.hint_button.pressed.emit()
		app.hint_button.pressed.emit()
		app.climb_button.pressed.emit()
		steps += 1


func _run() -> void:
	_clean()
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for i in range(4):
		await process_frame
	var sheets = app.sheets
	var daily_button = sheets.daily_button

	expect(daily_button.text == "Today's board", "the Menu button starts as Today's board")
	expect(daily_button.get_combined_minimum_size().y >= 44.0, "Today's board is at least 44 pt tall")
	expect(daily_button.accessibility_description == "Plays the same board as everyone today. Does not change your progress.",
		"Today's board has its accessibility description")

	var journey_level: int = int(app.state["level"])
	var unlocked_before: int = int(app.state["unlocked"])
	var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
	expect(journey_level == 0 and unlocked_before == 1, "a fresh save starts at journey board 1 with one board open")

	# Start today's board.
	daily_button.pressed.emit()
	expect(int(app.state["level"]) == today_index, "Today's board loads Daily.index_for(today, COUNT)")
	expect(int(app.state["unlocked"]) == unlocked_before, "starting today's board leaves unlocked boards unchanged")
	expect(int(app.journey_state.get("level", -1)) == journey_level, "the journey level is remembered")
	expect(daily_button.text == "Back to my boards", "the same button reads Back to my boards")
	expect(sheets.previous_button.disabled and sheets.next_button.disabled,
		"journey navigation is paused while today's board is open")
	expect(sheets.daily_label.text == Daily.status_text(Daily.today()) and sheets.daily_label.text.begins_with("A new board"),
		"the status before the solve says a new board is ready (got %s)" % sheets.daily_label.text)

	# Solve today's board by Hint and Climb.
	_solve_by_hints(app)
	expect(Rules.complete(app.level, app.state["path"]), "today's board is genuinely solved by Hint")
	expect(Daily.is_solved(Daily.today()), "solving today's board records it for today")
	expect(sheets.daily_label.text.begins_with("Today's board is solved."), "the status says Today's board is solved.")
	expect(app.solve_label.text.contains("steps"), "the solve line shows the climb on Today's board")
	expect(int(app.state["unlocked"]) == unlocked_before, "solving today's board does not unlock journey boards")
	expect(int(Progress.load_saved()["level"]) == journey_level, "the saved file still points at the journey")
	expect(int(Progress.load_saved()["unlocked"]) == unlocked_before, "the saved unlocked count is unchanged")
	expect(Milestones.solved_count() == 0, "a daily solve does not count toward badges")

	# Back to the journey.
	daily_button.pressed.emit()
	expect(int(app.state["level"]) == journey_level, "Back to my boards returns to the journey level")
	expect(app.journey_state.is_empty(), "returning clears the saved journey copy")
	expect(daily_button.text == "Today's board", "the button reads Today's board again")
	expect(int(app.state["unlocked"]) == unlocked_before, "unlocked boards are still unchanged after returning")
	expect(sheets.daily_label.text.begins_with("Today's board is solved."), "the status keeps the daily solve")

	# A journey solve feeds the badge line.
	for word in Factory.reference_solution(journey_level):
		app.qa_climb(word)
	expect(Rules.complete(app.level, app.state["path"]), "journey board 1 is solved through the moves")
	expect(Milestones.solved_count() == 1, "solving journey board 1 counts once")
	expect(int(app.state["unlocked"]) == unlocked_before + 1, "solving journey board 1 unlocks board 2")
	expect(sheets.badge_label.text.contains("9 more boards to the First Ten badge."),
		"the badge line shows the next goal (got \"%s\")" % sheets.badge_label.text)

	app.queue_free()
	await process_frame
	_clean()
	print("daily flow checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
