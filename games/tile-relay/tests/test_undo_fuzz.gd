extends SceneTree
## Undo and rapid-input fuzz (QA checklist G4/F2): 1,000 seeded steps of random
## legal moves, undos, restarts and double taps on the real main scene. Every
## undo must restore the snapshot taken before the move it reverses, and the
## scene's history must stay in step with a local snapshot stack.
const Rules = preload("res://scripts/rules.gd")
const SAVE := "user://tile_relay_v1.cfg"
const SEED := 20261211
const STEPS := 1000
const PLAY_CHANCE := 0.6
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("run")


func clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func legal_pairs(g: Array) -> Array:
	var out: Array = []
	for a in range(36):
		if g[a] == 0:
			continue
		for b in range(a + 1, 36):
			if not Rules.route(g, a, b).is_empty():
				out.append([a, b])
	return out


func occupied(g: Array) -> Array:
	var out: Array = []
	for i in range(36):
		if g[i] != 0:
			out.append(i)
	return out


func run() -> void:
	clear_save()
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var stack: Array = []
	var moves := 0
	var undos := 0
	var restarts := 0
	var double_taps := 0
	for step in range(STEPS):
		if scene.selected != -1:
			scene.tap(scene.selected)
		expect(scene.selected == -1, "step %d: selection cleared" % step)
		if step % 50 == 49:
			var cells := occupied(scene.grid)
			if not cells.is_empty():
				var before: Array = scene.grid.duplicate()
				var depth: int = scene.history.size()
				var tile: int = cells[rng.randi_range(0, cells.size() - 1)]
				scene.tap(tile)
				scene.tap(tile)
				expect(scene.grid == before, "step %d: double tap left grid unchanged" % step)
				expect(scene.history.size() == depth, "step %d: double tap added no history" % step)
				expect(scene.selected == -1, "step %d: double tap ends unselected" % step)
				double_taps += 1
		var pairs := legal_pairs(scene.grid)
		var want_move := rng.randf() < PLAY_CHANCE
		if want_move and not pairs.is_empty():
			var pair: Array = pairs[rng.randi_range(0, pairs.size() - 1)]
			stack.append(scene.grid.duplicate())
			scene.tap(pair[0])
			scene.tap(pair[1])
			expect(scene.grid[pair[0]] == 0 and scene.grid[pair[1]] == 0, "step %d: move cleared %s" % [step, pair])
			moves += 1
		elif not stack.is_empty():
			var snapshot: Array = stack.pop_back()
			scene.undo()
			expect(scene.grid == snapshot, "step %d: undo restored the snapshot" % step)
			undos += 1
		elif not pairs.is_empty():
			var pair2: Array = pairs[rng.randi_range(0, pairs.size() - 1)]
			stack.append(scene.grid.duplicate())
			scene.tap(pair2[0])
			scene.tap(pair2[1])
			expect(scene.grid[pair2[0]] == 0 and scene.grid[pair2[1]] == 0, "step %d: move cleared %s" % [step, pair2])
			moves += 1
		else:
			scene.restart()
			stack.clear()
			restarts += 1
		expect(scene.history.size() == stack.size(), "step %d: history %d matches stack %d" % [step, scene.history.size(), stack.size()])
	clear_save()
	print("undo fuzz checks=%d failures=%d moves=%d undos=%d restarts=%d double_taps=%d" % [checks, failures, moves, undos, restarts, double_taps])
	quit(1 if failures > 0 else 0)
