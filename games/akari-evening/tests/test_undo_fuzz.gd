extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## taps on open squares, each one undone through the Undo button, with the full
## game state compared after every undo. Boards are random, starting positions vary
## (some lamps and notes committed, never enough to finish the board).
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Daily = preload("res://scripts/daily.gd")
const MOVES := 1000
const MOVES_PER_BOARD := 40
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("undo fuzz watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	HintLog.clear_all()
	Milestones.clear_all()
	Daily.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything a move can change: the saved state, the journey copy, the undo depth.
func _snapshot(scene: Node) -> String:
	return JSON.stringify({"state": scene.state, "journey": scene.journey_state,
		"history": scene.history.size()})


func _run() -> void:
	_clean()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame

	var moves := 0
	var changed := 0
	var mismatches := 0
	while moves < MOVES:
		# New board and a random starting position, reached through the real taps.
		var board: int = rng.randi_range(0, Factory.COUNT - 1)
		Progress.set_level(scene.state, board)
		scene._load_level()
		var size: int = int(scene.level["size"])
		var open: Array = []
		for i in range(size * size):
			if Rules.blank(scene.level)[i] != 3:
				open.append(i)
		var commit: int = rng.randi_range(0, open.size() - 2)
		for k in range(commit):
			scene._tap(open[k])
		for step in range(MOVES_PER_BOARD):
			var index: int = open[rng.randi_range(0, open.size() - 1)]
			var before: String = _snapshot(scene)
			scene._tap(index)
			if _snapshot(scene) != before:
				changed += 1
			scene.undo_button.pressed.emit()
			if _snapshot(scene) != before:
				mismatches += 1
				if mismatches <= 5:
					push_error("FAIL: undo did not restore board %d after tapping cell %d" % [board + 1, index])
			moves += 1
			if moves % 10 == 0:
				await process_frame
			if moves >= MOVES:
				break

	expect(moves == MOVES, "%d random moves were made and undone" % moves)
	expect(changed == MOVES, "every random move changed the board (%d of %d)" % [changed, MOVES])
	expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

	scene.queue_free()
	await process_frame
	_clean()
	print("Akari undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
	quit(1 if failures > 0 else 0)
