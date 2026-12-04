extends SceneTree
const R = preload("res://scripts/rules.gd")
const SAVE = "user://domino_quilt_v1.cfg"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var items := R.load_puzzles()
	check(items.size() == 24, "board count %d" % items.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var forced_solved := 0
	for p in items:
		forced_solved += check_forced_from_empty(p)
		check_partial_states(p, rng)
		check_wrong_pair(p)
	print("forced-only solvable: %d/24" % forced_solved)
	await scene_test()
	print("hints checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

func in_solution(p: Dictionary, a: int, b: int) -> bool:
	return R.in_solution(p, a, b)

# Returns 1 when forced moves alone solve the board, else 0.
func check_forced_from_empty(p: Dictionary) -> int:
	var pairs: Array = []
	while true:
		var step: Dictionary = R.forced_move(p, pairs)
		if step.is_empty():
			break
		var pair: Array = step["pair"]
		var a := int(pair[0])
		var b := int(pair[1])
		check(in_solution(p, a, b), "forced pair %d-%d not in solution, board %d" % [a, b, int(p.id)])
		check(R.can_add(a, b, p, pairs), "forced pair %d-%d illegal, board %d" % [a, b, int(p.id)])
		pairs.append([a, b])
		if pairs.size() > int(p.values.size()) / 2:
			break
	return 1 if R.solved(p, pairs) else 0

func check_partial_states(p: Dictionary, rng: RandomNumberGenerator) -> void:
	for s in range(20):
		var subset: Array = []
		for pair in p.solution:
			if rng.randf() < 0.5:
				subset.append(pair.duplicate())
		var step: Dictionary = R.forced_move(p, subset)
		if step.is_empty():
			continue
		var pair: Array = step["pair"]
		var a := int(pair[0])
		var b := int(pair[1])
		check(in_solution(p, a, b), "partial state %d forced %d-%d not in solution, board %d" % [s, a, b, int(p.id)])
		check(R.can_add(a, b, p, subset), "partial state %d forced %d-%d illegal, board %d" % [s, a, b, int(p.id)])

func find_wrong_candidate(p: Dictionary) -> Array:
	var n := int(p.values.size())
	var w := int(p.w)
	for a in range(n):
		for b in [a + 1, a + w]:
			if R.can_add(a, b, p, []) and not in_solution(p, a, b):
				return [a, b]
	return []

func check_wrong_pair(p: Dictionary) -> void:
	check(R.wrong_pairs(p, p.solution).is_empty(), "solution has wrong pairs, board %d" % int(p.id))
	var cand := find_wrong_candidate(p)
	check(cand.size() == 2, "no wrong candidate, board %d" % int(p.id))
	if cand.size() != 2:
		return
	var wrong: Array = R.wrong_pairs(p, [cand])
	check(wrong.size() == 1 and wrong[0] == cand, "wrong_pairs did not return the candidate, board %d" % int(p.id))

func scene_test() -> void:
	clear_save()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_board(0)
	game.reset_board()
	var p: Dictionary = game.p
	var cand := find_wrong_candidate(p)
	check(cand.size() == 2, "scene: no wrong candidate")
	if cand.size() == 2:
		game.tap(cand[0])
		game.tap(cand[1])
		check(game.pairs.size() == 1, "scene: wrong pair not placed")
		var before: int = game.history.size()
		game.hint()
		check(game.pairs.is_empty(), "scene: wrong pair not lifted")
		check(game.history.size() == before + 1, "scene: history did not grow by one")
		check(str(game.message.text).contains("Lifted"), "scene: message lacks Lifted: %s" % game.message.text)
		game.undo()
		check(game.pairs.size() == 1 and R.wrong_pairs(p, game.pairs).size() == 1, "scene: undo did not restore wrong pair")
	game.reset_board()
	var taps := 0
	while not game.R.solved(p, game.pairs) and taps < 30:
		game.hint()
		taps += 1
	check(game.R.solved(p, game.pairs), "scene: hints did not solve board 0 within 30 taps")
	game.queue_free()
	await process_frame
	clear_save()

func clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", detail)
	return ok
