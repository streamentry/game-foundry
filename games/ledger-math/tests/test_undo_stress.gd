extends SceneTree
## Undo gate: Clear is one undoable step, and after any random action (tap a square,
## tap a tile, hint, clear) an undo restores the exact numbers and hint marks from
## before the action. 1,000 seeded actions on the real main scene.
const SCENE := "res://scenes/main.tscn"
const SAVE := "user://playtest_v1.json"
const ITERATIONS := 1000
const RESET_DEPTH := 150
const UNDO_CHANCE := 0.6
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var scene: Node = load(SCENE).instantiate()
	root.add_child(scene)
	await _settle(4)

	_direct_clear_undo(scene)
	_stress(scene)

	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("undo checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Two numbers written, Clear, a second Clear, then Undo: the board comes back exactly.
func _direct_clear_undo(scene: Node) -> void:
	scene.qa_reset(7)
	for b in 2:
		var cell: Vector2i = scene._blank_cell(b)
		scene.tap_cell(cell.x, cell.y)
		scene.tap_tile(scene._tile_for_value(scene._solution_at(cell)))
	var snap_assign: Array = scene.assign.duplicate()
	var snap_hinted: Array = scene.hinted.duplicate()
	expect(snap_assign[0] >= 0 and snap_assign[1] >= 0, "two numbers are written before Clear")

	var depth: int = scene.undo_stack.size()
	scene.clear_page()
	expect(scene._filled() == 0, "Clear empties every square")
	expect(scene.undo_stack.size() == depth + 1, "Clear is one undo step")
	expect(scene.note == "Page cleared. Undo brings it back.", "Clear says it can be undone")

	scene.clear_page()
	expect(scene.note == "The page is already clear.", "Clear on an empty page says so")
	expect(scene.undo_stack.size() == depth + 1, "Clear on an empty page adds no undo step")

	scene.undo()
	expect(scene.assign == snap_assign and scene.hinted == snap_hinted,
		"Undo after Clear restores the numbers and hint marks exactly")

	# A page that had help keeps its help record through Clear and Undo.
	scene.hint_page()
	expect(scene.helped, "a hint records help")
	scene.clear_page()
	expect(scene.helped, "Clear keeps the help record")
	scene.undo()
	expect(scene.helped, "Undo keeps the help record")


func _stress(scene: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204
	scene.qa_reset(rng.randi_range(1, 100000))
	var undone := 0
	var kinds := {0: 0, 1: 0, 2: 0, 3: 0}
	for i in ITERATIONS:
		if scene.done or scene.undo_stack.size() >= RESET_DEPTH:
			scene.qa_reset(rng.randi_range(1, 100000))
		var before_assign: Array = scene.assign.duplicate()
		var before_hinted: Array = scene.hinted.duplicate()
		var depth: int = scene.undo_stack.size()
		var kind := rng.randi_range(0, 3)
		kinds[kind] += 1
		_random_action(scene, rng, kind)
		if scene.done or scene.undo_stack.size() <= depth:
			continue
		if rng.randf() < UNDO_CHANCE:
			scene.undo()
			undone += 1
			expect(scene.assign == before_assign and scene.hinted == before_hinted,
				"iteration %d (action %d): undo restores the exact board" % [i, kind])
	print("undo stress: %d actions, %d undone, kinds tap_cell=%d tap_tile=%d hint=%d clear=%d" % [
		ITERATIONS, undone, kinds[0], kinds[1], kinds[2], kinds[3]])
	expect(undone > 0, "the stress run undid at least one action")


func _random_action(scene: Node, rng: RandomNumberGenerator, kind: int) -> void:
	match kind:
		0:
			var blanks: Array = scene.puzzle["blanks"]
			var cell: Array = blanks[rng.randi_range(0, blanks.size() - 1)]
			scene.tap_cell(cell[0], cell[1])
		1:
			scene.tap_tile(rng.randi_range(0, scene.puzzle["tray"].size() - 1))
		2:
			scene.hint_page()
		3:
			scene.clear_page()
