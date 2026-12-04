extends SceneTree
## Undo stress (G4) and spin behaviour (F2/F4): random play with undo, input during a spin, reduced motion.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const OPS: int = 1000
const UNDO_CHANCE: float = 0.35
const MAX_PRINTED: int = 10
const DIRS: Array = ["left", "right", "up", "down"]
var checks: int = 0
var failures: int = 0
var printed: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if printed < MAX_PRINTED:
			printed += 1
			push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(120.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Undo stress watchdog: test did not exit")
	quit(1)


func _run() -> void:
	Progress.remove_files()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		Progress.remove_files()
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await _part_undo_stress(app)
	await _part_spin(app)
	await _part_reduced_motion(app)
	app.queue_free()
	await process_frame
	Progress.remove_files()
	print("test_undo_stress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## Pops the expected snapshot and checks that undo restores it exactly.
func _undo_checked(app, history: Array) -> void:
	var expected: String = history.pop_back()
	app._undo()
	expect(JSON.stringify(app.state) == expected, "undo restores the exact prior state")


## Part 1: 1000 seeded operations mixing moves and undos; history mirrors the undo stack.
func _part_undo_stress(app) -> void:
	app.reduce_motion = true
	app.qa_reset(424242)
	var history: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261205
	for op in OPS:
		if not history.is_empty() and rng.randf() < UNDO_CHANCE:
			_undo_checked(app, history)
		else:
			var dir: String = DIRS[rng.randi_range(0, DIRS.size() - 1)]
			var before: String = JSON.stringify(app.state)
			var moves: int = int(app.state["moves"])
			app._move(dir)
			if int(app.state["moves"]) == moves + 1:
				history.append(before)
			else:
				expect(JSON.stringify(app.state) == before, "refused %s changed nothing (op %d)" % [dir, op])
		if bool(app.state["over"]):
			if history.is_empty():
				expect(false, "locked board with nothing to undo (op %d)" % op)
			else:
				_undo_checked(app, history)
		expect(app.undo_stack.size() == history.size(), "undo stack matches history after op %d" % op)


## Part 2: a rotation spins, input during the spin applies at once, and the spin ends at rest.
func _part_spin(app) -> void:
	app.reduce_motion = false
	app.qa_reset(777)
	var rot: String = _changing_rotation(app.state)
	if rot.is_empty():
		print("test_undo_stress: spin checks skipped, no changing rotation for seed 777")
		return
	var moves: int = int(app.state["moves"])
	app._move(rot)
	expect(int(app.state["moves"]) == moves + 1, "rotation %s counts as one move" % rot)
	expect(app.spin_tween != null and app.spin_tween.is_valid(), "rotation starts a spin tween")
	expect(app.board.progress > 0.0, "spin starts with the rings still turning")
	var second: String = _changing_move(app.state)
	if second.is_empty():
		expect(bool(app.state["over"]), "no legal move after the rotation means game over")
	else:
		app._move(second)
		expect(int(app.state["moves"]) == moves + 2, "input during the spin is applied at once")
	await create_timer(0.5).timeout
	expect(is_equal_approx(app.board.progress, 0.0), "spin ends at rest")


## Part 3: with reduced motion, a rotation snaps with no sweep.
func _part_reduced_motion(app) -> void:
	app.reduce_motion = true
	app.qa_reset(31337)
	var rot: String = _changing_rotation(app.state)
	if rot.is_empty():
		print("test_undo_stress: reduced-motion check skipped, no changing rotation for seed 31337")
		return
	var moves: int = int(app.state["moves"])
	app._move(rot)
	expect(int(app.state["moves"]) == moves + 1, "reduced-motion rotation %s counts as one move" % rot)
	expect(app.board.progress == 0.0, "reduced motion: no sweep after a rotation")


## First of left/right that changes the board and is not blocked by lack of fuel, or "".
func _changing_rotation(state: Dictionary) -> String:
	for d in ["left", "right"]:
		if bool(Rules.preview(state["cells"], d)["changed"]) and not Rules.rotation_blocked(state):
			return d
	return ""


## First legal (changing, not fuel-blocked) direction, or "" when none exists.
func _changing_move(state: Dictionary) -> String:
	var legal: Array = Rules.legal_moves(state["cells"], int(state["fuel"]))
	if legal.is_empty():
		return ""
	return String(legal[0])
