extends SceneTree
## The solved state on the real scene: the goal board and the planks take the ACCENT border and the goal
## says "Goal reached" once the ladder is climbed; they go back to RAIL and "GOAL" after Undo or Start again;
## the same holds with reduced motion.
const Factory = preload("res://scripts/level_factory.gd")
const Look = preload("res://scripts/look.gd")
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
		push_error("FAIL: solved state watchdog, the test did not finish")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()


func _border(box: Control) -> Color:
	var shape := box.get_theme_stylebox("panel") as StyleBoxFlat
	return shape.border_color if shape != null else Color(0, 0, 0, 0)


## Checks the goal board, every plank and the ladder flag against the expected state.
func _check(app, solved: bool, label: String) -> void:
	var want: Color = Look.ACCENT if solved else Look.RAIL
	expect(app.ladder.solved == solved, "%s: the ladder says solved is %s" % [label, str(solved)])
	expect(app.ladder.goal_board.accessibility_name == (("Goal reached: %s" if solved else "GOAL: %s") % app.level["goal"]),
		"%s: the goal is announced as %s (got %s)" % [label, "reached" if solved else "GOAL", app.ladder.goal_board.accessibility_name])
	expect(_border(app.ladder.goal_board) == want, "%s: the goal board border is %s" % [label, "ACCENT" if solved else "RAIL"])
	expect(app.ladder.planks.size() == app.state["path"].size(), "%s: one plank for START and each climbed word" % label)
	for plank in app.ladder.planks:
		expect(_border(plank) == want, "%s: every plank border is %s" % [label, "ACCENT" if solved else "RAIL"])


func _run() -> void:
	_clean()
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var route: Array = Factory.reference_solution(0)

	app.qa_climb(route[0])
	await process_frame
	_check(app, false, "one step")

	app.qa_climb(route[1])
	await process_frame
	_check(app, true, "solved")

	app.undo_button.pressed.emit()
	await process_frame
	_check(app, false, "after Undo")

	app.qa_climb(route[1])
	await process_frame
	_check(app, true, "solved again after Undo")

	app.sheets.restart_button.pressed.emit()
	await process_frame
	_check(app, false, "after Start again")

	app._set_reduced_motion(true, false)
	for word in route:
		app.qa_climb(word)
	await process_frame
	_check(app, true, "solved with reduced motion")
	expect(app.state["path"] == route, "the reduced-motion climb is the route")

	app.queue_free()
	await process_frame
	_clean()
	print("solved state checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
