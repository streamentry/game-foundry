extends SceneTree
## Daily five, forgiving streak, journey badges and the visible goal line on the real scene
## (QA checklist P2, P3, P4, P5). Daily keeps its own mode: no second daily button is added.

const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Model = preload("res://scripts/game_state.gd")
const Factory = preload("res://scripts/shape_factory.gd")
const Save = preload("res://scripts/local_store.gd")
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
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("daily flow watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()
	for path in [Save.SAVE_PATH, Save.SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Cut the current journey shape at its lowest-error reachable line and move on.
func _solve_journey(scene: Node) -> void:
	var reference: Dictionary = Factory.reference_solution(scene.state["level_index"])
	scene.board.angle_degrees = reference["angle"]
	scene.board.offset = reference["offset"]
	scene._cut_shape()
	scene._next_shape()


func _run() -> void:
	_clean()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame

	expect(scene.daily_button.custom_minimum_size.y >= 44.0, "daily button is at least 44 pt tall")
	expect(scene.daily_status_label.text == Daily.status_text(scene.state["daily_day"]),
		"daily status label shows Daily.status_text for the daily day")
	expect(scene.daily_status_label.text == "A new board is ready today.", "daily status before any solve")
	expect(scene.journey_label.text == "10 more boards to the First Ten badge.", "journey shows the first goal")

	# Journey level one solved: one board counted, goal line updated, no badge yet.
	_solve_journey(scene)
	expect(Milestones.solved_count() == 1, "solving journey level one counts one board")
	expect(scene.journey_label.text == "9 more boards to the First Ten badge.",
		"goal line reads 9 more after one solve (%s)" % scene.journey_label.text)
	expect(scene.state["level_index"] == 1 and Model.passed_count(scene.state) == 1,
		"journey moved to level two after the pass")

	# Daily five: a partial set does not count; the full set records one solve for the day.
	var day: String = scene.state["daily_day"]
	var journey_before: int = scene.state["level_index"]
	var passed_before: int = Model.passed_count(scene.state)
	scene._switch_mode("daily")
	expect(scene.state["mode"] == "daily", "daily mode is entered from the existing button")
	expect(scene.state["level_index"] == journey_before and Model.passed_count(scene.state) == passed_before,
		"entering daily leaves the journey position and unlocks unchanged")
	for round in range(Model.DAILY_ROUNDS):
		scene.board.angle_degrees = 0.0
		scene.board.offset = 0.0
		scene._cut_shape()
		if round == Model.DAILY_ROUNDS - 2:
			expect(not Daily.is_solved(day), "four of five daily rounds do not count as a solve")
		if round < Model.DAILY_ROUNDS - 1:
			scene._next_shape()
	expect(Model.daily_complete(scene.state), "all five daily rounds are scored")
	expect(Daily.is_solved(day), "a complete daily set records a solve for the day")
	expect(Daily.streak(day) == 1, "first daily solve starts a one-day streak")
	expect(scene.daily_status_label.text == "Today's board is solved.",
		"daily label says solved after the set (%s)" % scene.daily_status_label.text)
	expect(Milestones.solved_count() == 1, "daily sets do not count as journey boards")

	# Back to the journey: same level, same unlocks, goal line unchanged.
	scene._switch_mode("levels")
	expect(scene.state["mode"] == "levels" and scene.state["level_index"] == journey_before,
		"switching back returns to the journey level")
	expect(Model.passed_count(scene.state) == passed_before, "journey unlocks unchanged by daily")
	expect(scene.journey_label.text == "9 more boards to the First Ten badge.", "goal line unchanged after daily")

	# Tenth board: the badge line is appended to the solve message and the next goal moves on.
	for i in range(8):
		_solve_journey(scene)
	# The tenth solve is cut without moving on, so its status message stays on screen.
	var tenth: Dictionary = Factory.reference_solution(scene.state["level_index"])
	scene.board.angle_degrees = tenth["angle"]
	scene.board.offset = tenth["offset"]
	scene._cut_shape()
	expect(Milestones.solved_count() == 10, "ten journey boards solved (%d)" % Milestones.solved_count())
	expect(scene.status_label.text.contains("You earned the First Ten badge."),
		"tenth solve announces the First Ten badge")
	expect(scene.journey_label.text == "Badges: First Ten  •  15 more boards to the Quarter Hundred badge.",
		"badge and next goal shown together (%s)" % scene.journey_label.text)

	_clean()
	scene.queue_free()
	await process_frame
	_clean()
	print("Good Eye daily flow: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
