extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random legal climbs, each made
## through the letter controls and Climb and undone through undo_button, with the saved state, the letter
## being tried and the Start-again history compared after every undo. Also: Undo drops a letter that is
## only being tried before it takes back a step, and Undo after Start again brings the whole climb back.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Words = preload("res://scripts/words.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const MOVES := 1000
const MOVES_PER_BOARD := 40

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
		push_error("FAIL: undo fuzz watchdog, the test did not finish")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()


## Everything an Undo can change: the saved climb, the letter being tried, Start-again history, journey copy.
func _snapshot(app) -> String:
	return JSON.stringify({"state": app.state, "before": app.before_restart, "chosen": app.chosen,
		"trying": app.trying, "journey": app.journey_state})


## Real words one letter from the current rung, other than the goal, that the rules accept now.
func _legal(app) -> Array:
	var now := Rules.current(app.level, app.state["path"])
	var out: Array = []
	for word in Words.neighbours(now):
		if word != app.level["goal"] and Rules.check_step(app.level, app.state["path"], word) == "":
			out.append(word)
	return out


func _run() -> void:
	_clean()
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app._set_reduced_motion(true, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129

	var moves := 0
	var boards := 0
	var mismatches := 0
	var attempts := 0
	while moves < MOVES and attempts < 20000:
		attempts += 1
		var board: int = rng.randi_range(0, Factory.COUNT - 1)
		Progress.set_level(app.state, board)
		app._load_level()
		var route: Array = Factory.reference_solution(board)
		for k in rng.randi_range(0, route.size() - 2):
			app.qa_climb(route[k])
		var used := false
		for step in MOVES_PER_BOARD:
			var options := _legal(app)
			if options.is_empty():
				break   # a dead end after this prefix: another board
			var word: String = options[rng.randi_range(0, options.size() - 1)]
			var before := _snapshot(app)
			var size_before: int = app.state["path"].size()
			app.qa_try(word)
			app.climb_button.pressed.emit()
			if app.state["path"].size() != size_before + 1 or app.state["path"][-1] != word:
				mismatches += 1
				push_error("FAIL: legal word %s on board %d was not climbed" % [word, board + 1])
			app.undo_button.pressed.emit()
			if _snapshot(app) != before:
				mismatches += 1
				if mismatches <= 5:
					push_error("FAIL: undo did not restore board %d after %s" % [board + 1, word])
			moves += 1
			used = true
			if moves % 10 == 0:
				await process_frame
			if moves >= MOVES:
				break
		boards += int(used)
	expect(moves == MOVES, "%d random legal climbs were made and undone (%d boards)" % [moves, boards])
	expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)
	expect(Progress.load_saved()["path"] is Array, "the saved file still loads after the fuzz run")

	# A letter only being tried is dropped first; the next Undo takes back the step.
	_clean()
	Progress.set_level(app.state, 0)
	app._load_level()
	var route0: Array = Factory.reference_solution(0)
	app.qa_climb(route0[0])
	app.qa_try(_legal(app)[0])
	expect(app._changed() and app.chosen >= 0, "a letter is being tried before Undo")
	app.undo_button.pressed.emit()
	expect(app.state["path"] == [route0[0]] and app.chosen == -1 and app.trying == "", "Undo drops the letter being tried first")
	app.undo_button.pressed.emit()
	expect(app.state["path"].is_empty(), "the next Undo takes back the step")

	# Undo after Start again brings the whole climb back.
	app.qa_climb(route0[0])
	app.qa_climb(_legal(app)[0])
	var climb: Array = app.state["path"].duplicate()
	app.sheets.restart_button.pressed.emit()
	expect(app.state["path"].is_empty() and app.before_restart == climb, "Start again clears the climb and keeps it for Undo")
	expect(not app.undo_button.disabled, "Undo is on after Start again")
	app.undo_button.pressed.emit()
	expect(app.state["path"] == climb and app.before_restart.is_empty(), "Undo after Start again brings the whole climb back")

	app.queue_free()
	await process_frame
	_clean()
	print("undo fuzz checks=%d failures=%d moves=%d" % [checks, failures, moves])
	quit(1 if failures > 0 else 0)
