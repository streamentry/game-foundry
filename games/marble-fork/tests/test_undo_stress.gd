extends SceneTree

const R = preload("res://scripts/rules.gd")
const SAVE := "user://marble_fork_v1.cfg"
const SEED := 20261204
const STEPS := 1000

var checks := 0
var failures := 0
var undo_comparisons := 0
var random_undos := 0
var backup := PackedByteArray()
var had_backup := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + name)

func restore_save() -> void:
	if had_backup:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func run() -> void:
	if FileAccess.file_exists(SAVE):
		had_backup = true
		backup = FileAccess.get_file_as_bytes(SAVE)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var previous_motion: bool = scene.motion.reduced_motion
	scene.motion.reduced_motion = true

	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for step in range(STEPS):
		var moves: Array = R.moves(scene.board)
		# Dead end or occasional jump to a fresh random board.
		if moves.is_empty() or rng.randf() < 0.05:
			scene.open_board(rng.randi_range(0, R.BOARDS.size() - 1))
			continue
		if not scene.history.is_empty() and rng.randf() < 0.3:
			var expected: int = scene.history[scene.history.size() - 1]
			scene.undo()
			check(scene.board == expected, "step %d: plain undo restores last board" % step)
			random_undos += 1
			continue
		var before_board: int = scene.board
		var before_size: int = scene.history.size()
		var m: Vector2i = moves[rng.randi_range(0, moves.size() - 1)]
		var after: int = R.jump(before_board, m.x, m.y)
		scene.tap(m.x)
		scene.tap(m.y)
		check(scene.board == after and scene.history.size() == before_size + 1, "step %d: move applied" % step)
		scene.undo()
		check(scene.board == before_board and scene.history.size() == before_size, "step %d: undo restores record" % step)
		undo_comparisons += 1
		scene.tap(m.x)
		scene.tap(m.y)
		check(scene.board == after, "step %d: redo matches jump" % step)

	scene.motion.reduced_motion = previous_motion
	scene.queue_free()
	await process_frame
	restore_save()
	print("undo comparisons=%d plain undos=%d" % [undo_comparisons, random_undos])
	print("test_undo_stress: checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
