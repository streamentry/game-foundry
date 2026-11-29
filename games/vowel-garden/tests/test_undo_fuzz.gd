extends SceneTree
## Undo returns the exact state (QA checklist G4), on the real scene.
## Each round makes one move through the game's own move path (_set_entry, the path
## taps and hints use). If the move changed the saved state, Undo runs and the full
## state must match the snapshot taken before the move. Some moves complete a board,
## so the unlocked count is covered as well.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const ROUNDS := 1000
const MAX_ATTEMPTS := 200000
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
	DailyBoard.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _empty_slots(entries: Array) -> Array:
	var out: Array = []
	for i in range(entries.size()):
		if int(entries[i]) == 0:
			out.append(i)
	return out


func _run() -> void:
	_clean()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var rounds := 0
	var attempts := 0
	var no_change := 0
	var solving_moves := 0
	var unlock_moves := 0
	while rounds < ROUNDS and attempts < MAX_ATTEMPTS:
		attempts += 1
		var answer: Array = Factory.reference_solution(int(scene.state["level"]))
		var index := rng.randi_range(0, answer.size() - 1)
		var value := int(answer[index]) if rng.randf() < 0.4 else rng.randi_range(0, 5)

		var before := JSON.stringify(scene.state)
		var unlocked_before := int(scene.state["unlocked"])
		scene._set_entry(index, value)
		if JSON.stringify(scene.state) == before:
			no_change += 1
			continue

		rounds += 1
		if Rules.complete(scene.level, scene.state["entries"]):
			solving_moves += 1
		if int(scene.state["unlocked"]) != unlocked_before:
			unlock_moves += 1
		scene._undo()
		var restored := JSON.stringify(scene.state)
		expect(restored == before, "round %d: undo restores the full state" % rounds)
		if restored != before:
			push_error("before: " + before)
			push_error("after undo: " + restored)
			break

		# Keep moves that stick now and then, so boards fill up and later probes can solve them.
		var empty := _empty_slots(scene.state["entries"])
		if empty.size() > 1 and rng.randf() < 0.5:
			var slot: int = empty[rng.randi_range(0, empty.size() - 1)]
			scene._set_entry(slot, int(answer[slot]))
		elif empty.size() <= 1 and rng.randf() < 0.05:
			scene._restart()

	expect(rounds == ROUNDS, "%d undo rounds ran (%d)" % [ROUNDS, rounds])
	expect(solving_moves > 0, "some moves solved a board and were undone (%d)" % solving_moves)
	expect(unlock_moves > 0, "some moves changed the unlocked count and undo restored it (%d)" % unlock_moves)
	print("undo fuzz checks=%d failures=%d rounds=%d attempts=%d no_change=%d solving_moves=%d unlock_moves=%d"
		% [checks, failures, rounds, attempts, no_change, solving_moves, unlock_moves])
	scene.queue_free()
	await process_frame
	_clean()
	quit(1 if failures > 0 else 0)
