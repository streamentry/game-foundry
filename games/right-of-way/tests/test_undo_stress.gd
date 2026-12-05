extends SceneTree
## Headless undo stress on the real main scene: 1,000 seeded actions. Every undo must
## restore the exact JSON snapshot and history depth, and the save file must never be written.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const MAIN_SCENE: String = "res://scenes/main.tscn"
const ACTIONS: int = 1000
const RNG_SEED: int = 7
const QA_SEED: int = 424242
const UNDO_CHANCE: float = 0.3
const MIN_UNDOS: int = 200
const WATCHDOG_SECONDS: float = 60.0
var checks: int = 0
var failures: int = 0
var undos_checked: int = 0
var moves_made: int = 0
var refused_moves: int = 0
var resets: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(WATCHDOG_SECONDS)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("UndoStress watchdog: test did not finish")
	quit(1)


func _remove_save() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Undoes one step and checks it against the snapshot taken before the move.
func _check_undo(node: Node, stack: Array, label: String) -> void:
	var expected: String = stack.pop_back()
	node._undo()
	expect(JSON.stringify(node.game) == expected, "%s restores the exact snapshot" % label)
	expect(node.history.size() == stack.size(), "%s leaves history depth at %d" % [label, stack.size()])
	undos_checked += 1


func _run() -> void:
	_remove_save()
	var packed: PackedScene = load(MAIN_SCENE)
	expect(packed != null, "main scene loads")
	if packed == null:
		_finish()
		return
	var node: Node = packed.instantiate()
	root.add_child(node)
	await process_frame
	node.qa_reset(QA_SEED)

	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED
	var stack: Array = []
	for action_index in ACTIONS:
		if bool(node.game["over"]):
			node.qa_reset(QA_SEED + action_index)
			stack.clear()
			resets += 1
			continue
		if not stack.is_empty() and rng.randf() < UNDO_CHANCE:
			_check_undo(node, stack, "undo at action %d" % action_index)
			continue
		var dir: String = Rules.DIRECTIONS[rng.randi_range(0, Rules.DIRECTIONS.size() - 1)]
		var snapshot: String = JSON.stringify(node.game)
		var moves_before: int = int(node.game["moves"])
		node._move(dir)
		if int(node.game["moves"]) > moves_before:
			stack.append(snapshot)
			moves_made += 1
			expect(node.history.size() == stack.size(), "move %d grows history by one" % action_index)
		else:
			refused_moves += 1
			expect(JSON.stringify(node.game) == snapshot, "refused move %d leaves the game unchanged" % action_index)

	# Unwind everything still on the stack, checking each step.
	while not stack.is_empty():
		_check_undo(node, stack, "unwind to depth %d" % stack.size())

	print("UndoStress detail: undos=%d moves=%d refused=%d resets=%d" % [undos_checked, moves_made, refused_moves, resets])
	expect(undos_checked >= MIN_UNDOS, "at least %d undos verified (got %d)" % [MIN_UNDOS, undos_checked])
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "save file was not created by the stress run")

	node.queue_free()
	await process_frame
	_remove_save()
	_finish()


func _finish() -> void:
	print("UndoStress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
