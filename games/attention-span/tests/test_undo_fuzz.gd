extends SceneTree
## Undo stress for Attention Span (checklist G4). Drives the real scene's _move and _undo
## with seeded random swipes and checks that every undo restores the exact earlier state.
## Run with: godot --headless --path games/attention-span --script res://tests/test_undo_fuzz.gd
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const SEEDS: int = 50
const MOVES_PER_SEED: int = 25
var checks: int = 0
var failures: int = 0
var undos: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("Undo fuzz watchdog: scene did not finish")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app: Node = packed.instantiate()
	root.add_child(app)
	await process_frame
	var dirs: Array = Rules.DIRECTIONS
	for seed_index in SEEDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7000 + seed_index
		app.qa_reset(20261000 + seed_index)
		## snapshots[k] is the state before the k-th changing move, so Undo k must restore it.
		var snapshots: Array = []
		for step in MOVES_PER_SEED:
			var before_json: String = JSON.stringify(app.state)
			var depth_before: int = app.history.size()
			app._move(dirs[rng.randi() % dirs.size()])
			if app.history.size() == depth_before + 1:
				snapshots.append(before_json)
			else:
				## A no-op swipe must add no undo step and change nothing.
				expect(app.history.size() == depth_before, "a no-op swipe adds no undo step")
		expect(app.history.size() == snapshots.size(), "history depth matches the changing moves on seed %d" % seed_index)
		while not app.history.is_empty():
			var want: String = snapshots[app.history.size() - 1]
			app._undo()
			undos += 1
			expect(JSON.stringify(app.state) == want, "undo restores the exact state on seed %d, undo %d" % [seed_index, undos])
			expect(Rules.valid_state(app.state), "undo leaves a valid state on seed %d" % seed_index)
		var frozen: String = JSON.stringify(app.state)
		app._undo()
		expect(JSON.stringify(app.state) == frozen, "undo with empty history changes nothing")
	expect(undos >= 1000, "the fuzz exercised at least 1000 undo steps (%d)" % undos)
	print("UndoFuzz: %d checks, %d undo steps, %d failures" % [checks, undos, failures])
	app.queue_free()
	_cleanup()
	quit(0 if failures == 0 else 1)
