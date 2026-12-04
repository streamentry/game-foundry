extends SceneTree
## Undo on the real main scene: a seeded 1000-step random game where every undo is
## compared with the state recorded before that move, a restart that keeps history,
## an old save without history, and corrupt history entries in a save.
const R = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/kit/display.gd")
const SAVE := "user://playtest_v1.json"
const STEPS := 1000
const HISTORY_CAP := 40
var checks: int = 0
var failures: int = 0
var undos: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _write_raw(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _load_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	return scene


func _drop(scene: Node) -> void:
	root.remove_child(scene)
	scene.queue_free()
	await process_frame


func _hash(scene: Node) -> String:
	return str([scene.board, scene.moves, scene.turn, scene.finished])


func _run() -> void:
	_clear_save()
	Display.clear_saved()
	var scene := await _load_scene()
	await _stress(scene)
	await _drop(scene)
	_clear_save()
	Display.clear_saved()
	await _check_restart()
	await _check_old_save()
	await _check_corrupt_history()
	_clear_save()
	Display.clear_saved()
	print("undo stress checks=%d failures=%d undos=%d" % [checks, failures, undos])
	quit(1 if failures > 0 else 0)


func _stress(scene: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	scene.qa_reset(77)
	scene.set_landing_preview(false)
	# Mirrors main's history: one entry per human move, oldest dropped past the cap.
	var stack: Array = []
	for step in STEPS:
		if scene.finished:
			scene.qa_reset(77 + step)
			# qa_reset re-enables the landing preview, which would make a tap preview instead of commit.
			scene.set_landing_preview(false)
			stack.clear()
			continue
		expect(stack.size() == scene.history.size(), "step %d: history depth stack %d history %d" % [step, stack.size(), scene.history.size()])
		expect(R.total_stones(scene.board) == 12 * scene.stones, "step %d: stones are conserved" % step)
		var can_undo: bool = not scene.history.is_empty() and scene.turn == 0 and not scene.busy
		if can_undo and rng.randf() < 0.5:
			scene._undo()
			expect(_hash(scene) == stack.pop_back(), "step %d: undo restores the state before that move" % step)
			undos += 1
			continue
		var legal: Array = R.legal(scene.board, 0)
		if legal.is_empty() or scene.turn != 0 or scene.busy:
			expect(false, "step %d: a human turn with a legal move is open" % step)
			break
		var pit: int = legal[rng.randi() % legal.size()]
		stack.append(_hash(scene))
		if stack.size() > HISTORY_CAP:
			stack.pop_front()
		scene._on_pit(pit)
	expect(undos >= 300, "at least 300 undo comparisons were made: %d" % undos)
	print("undo stress comparisons=%d" % undos)


func _check_restart() -> void:
	var scene := await _load_scene()
	scene.qa_reset(5)
	scene.set_landing_preview(false)
	var before_third: Array = []
	var moves_before_third: int = -1
	for i in 3:
		if i == 2:
			before_third = scene.board.duplicate()
			moves_before_third = scene.moves
		scene._on_pit(R.legal(scene.board, 0)[0])
	expect(scene.history.size() == 3 and not scene.finished, "three player moves are recorded in a fresh game")
	var board_now: Array = scene.board.duplicate()
	var moves_now: int = scene.moves
	var history_now: int = scene.history.size()
	await _drop(scene)

	scene = await _load_scene()
	expect(scene.board == board_now, "a restart keeps the board")
	expect(scene.moves == moves_now, "a restart keeps the move count")
	expect(scene.history.size() == history_now and history_now == 3, "a restart keeps the history size: %d" % scene.history.size())
	scene._undo()
	expect(scene.board == before_third, "undo after a restart restores the board before the third move")
	expect(scene.moves == moves_before_third, "undo after a restart restores the move count")
	await _drop(scene)


func _check_old_save() -> void:
	_clear_save()
	var state := {"board": R.start(4), "turn": 0, "stones": 4, "moves": 0, "finished": false}
	_write_raw(JSON.stringify({"version": 1, "state": state}))
	var scene := await _load_scene()
	expect(scene.history.is_empty(), "a save without history loads with empty history")
	expect(scene.board == R.start(4), "a save without history loads its board")
	await _drop(scene)


func _check_corrupt_history() -> void:
	_clear_save()
	var state := {"board": R.start(4), "turn": 0, "stones": 4, "moves": 1, "finished": false,
		"history": [{"board": [1, 2], "moves": 0}, "junk", {"board": R.start(4), "moves": 0}]}
	_write_raw(JSON.stringify({"version": 1, "state": state}))
	var scene := await _load_scene()
	expect(scene.history.size() == 1, "corrupt history entries are dropped: %d kept" % scene.history.size())
	expect(scene.history.size() == 1 and scene.history[0]["board"] == R.start(4), "the valid history entry is kept")
	await _drop(scene)
