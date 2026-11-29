extends SceneTree
## Measurement only. For each pace, runs the same 200 seeds as test_sim.gd under
## two policies: the seeded random policy from test_sim.gd, and a deterministic
## one-ply greedy policy. Every state must stay valid. Low median moves are reported,
## never treated as a failure.
## The greedy policy is optimistic: it previews each swipe with the real apply_move,
## which includes the seeded spawn, so it can see the next spawn before choosing.
## Run with:
##   godot --headless --path games/attention-span --script res://tests/test_greedy_sim.gd
const Rules = preload("res://scripts/rules.gd")
const GAMES: int = 200
const MOVE_CAP: int = 2000
const GREEDY_ORDER: Array = ["up", "left", "right", "down"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	print("Note: the greedy policy is optimistic. It previews each swipe with the real apply_move, including the seeded spawn.")
	for pace in ["standard", "gentle"]:
		_run_policy("Greedy", pace, true)
		_run_policy("Random", pace, false)
	print("GreedySim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _run_policy(label: String, pace: String, greedy: bool) -> void:
	var lengths: Array = []
	var scores: Array = []
	var best_tiers: Array = []
	var dooms: Array = []
	var capped: int = 0
	for g in GAMES:
		var seed_value: int = 1000003 * (g + 1) + (17 if pace == "gentle" else 0)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var s: Dictionary = Rules.new_game(seed_value, {"pace": pace})
		expect(Rules.valid_state(s), "opening state valid (%s %s game %d)" % [label, pace, g])
		var best: int = _best_tier(s["board"])
		var moves: int = 0
		var guard: int = 0
		while not bool(s["over"]) and moves < MOVE_CAP and guard < 200000:
			guard += 1
			var r: Dictionary = {}
			if greedy:
				r = _greedy_choice(s)
				if not bool(r["changed"]):
					break
			else:
				r = Rules.apply_move(s, Rules.DIRECTIONS[rng.randi() % Rules.DIRECTIONS.size()])
				if not bool(r["changed"]):
					continue
			s = r["state"]
			moves += 1
			if not Rules.valid_state(s):
				expect(false, "state invalid after move %d (%s %s game %d)" % [moves, label, pace, g])
				break
			best = maxi(best, _best_tier(s["board"]))
		if moves >= MOVE_CAP:
			capped += 1
		lengths.append(moves)
		scores.append(int(s["score"]))
		best_tiers.append(best)
		dooms.append(_count_doom(s["board"]))
	var mean: float = 0.0
	for n in lengths:
		mean += float(n)
	mean /= float(lengths.size())
	print("%s %s: median moves %d, mean %.1f, min %d, max %d, median score %d, median best tier %d, median doomscroll at end %d, capped %d" % [
		label, pace, _median(lengths), mean, _min(lengths), _max(lengths),
		_median(scores), _median(best_tiers), _median(dooms), capped])


## Picks the legal swipe with the highest one-ply score. Ties go to the earlier
## direction in GREEDY_ORDER. Returns {"state", "changed": false} if none is legal.
func _greedy_choice(s: Dictionary) -> Dictionary:
	var pace: String = str(s["pace"])
	var chosen: Dictionary = {"state": s, "changed": false}
	var best_score: int = 0
	for dir in GREEDY_ORDER:
		var r: Dictionary = Rules.apply_move(s, dir)
		if not bool(r["changed"]):
			continue
		var sc: int = _score(s, r["state"], pace)
		if not bool(chosen["changed"]) or sc > best_score:
			chosen = r
			best_score = sc
	return chosen


## Points gained, plus 10 per empty cell, minus 15 per Doomscroll block, plus 4 per
## noise tile inside a focus aura, minus 3 per noise tile with timer <= 1. Minus 1000
## if the result has no legal move.
func _score(before: Dictionary, after: Dictionary, pace: String) -> int:
	var board: Array = after["board"]
	var gained: int = int(after["score"]) - int(before["score"])
	var empty: int = 0
	var doom: int = 0
	var low: int = 0
	for cell in board:
		if cell == null:
			empty += 1
			continue
		var d: Dictionary = cell
		if str(d["kind"]) == "doom":
			doom += 1
		elif int(d["tier"]) <= Rules.NOISE_MAX and int(d["timer"]) <= 1:
			low += 1
	var sc: int = gained + 10 * empty - 15 * doom + 4 * Rules.aura_cells(board).size() - 3 * low
	if not Rules.has_move(board, pace):
		sc -= 1000
	return sc


func _best_tier(board: Array) -> int:
	var best: int = 0
	for cell in board:
		if cell != null:
			best = maxi(best, int((cell as Dictionary)["tier"]))
	return best


func _count_doom(board: Array) -> int:
	var n: int = 0
	for cell in board:
		if cell != null and str((cell as Dictionary)["kind"]) == "doom":
			n += 1
	return n


## Same upper-middle convention as test_sim.gd: sorted[size / 2].
func _median(values: Array) -> int:
	var sorted: Array = values.duplicate()
	sorted.sort()
	return int(sorted[sorted.size() / 2])


func _min(values: Array) -> int:
	var sorted: Array = values.duplicate()
	sorted.sort()
	return int(sorted[0])


func _max(values: Array) -> int:
	var sorted: Array = values.duplicate()
	sorted.sort()
	return int(sorted[sorted.size() - 1])
