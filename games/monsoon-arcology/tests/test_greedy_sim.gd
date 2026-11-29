extends SceneTree
## Greedy one-ply look-ahead against the random policy on the same 200 seeds as
## test_sim.gd. The look-ahead is optimistic: it sees the seeded spawn of each move.
## Score of a candidate move = points gained
##   + 10 x empty cells after the move
##   - 1000 if the result is game over
##   + 3 x the highest plant tier on the board (the game-specific term: keep
##     pushing the growth ladder, not only the empty-cell count).
## Ties keep the first direction in the order up, left, right, down. Cap 2000.
const Rules = preload("res://scripts/rules.gd")
const GAMES: int = 200
const MOVE_CAP: int = 2000
const ATTEMPT_CAP: int = 20000
const GREEDY_ORDER: Array = ["up", "left", "right", "down"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var random: Dictionary = _random_policy()
	var random_lengths: Array = random["lengths"]
	var greedy: Dictionary = _greedy_policy()
	print("Random: median moves %.0f, min %d, max %d, game over %d of %d" % [_median(random_lengths), random_lengths[0], random_lengths[GAMES - 1], int(random["over"]), GAMES])
	print("Greedy: median moves %.0f, min %d, max %d, game over %d of %d, Arcology in %d games" % [
		_median(greedy["lengths"]), greedy["lengths"][0], greedy["lengths"][GAMES - 1], int(greedy["over"]), GAMES, int(greedy["wins"])])
	print("GreedySim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _median(values: Array) -> float:
	var sorted: Array = values.duplicate()
	sorted.sort()
	return float(sorted[GAMES / 2])


## The same random policy as test_sim.gd, so the two medians can be compared.
func _random_policy() -> Dictionary:
	var lengths: Array = []
	var over_count: int = 0
	var rng: int = 0x2545F491
	for game_index in range(GAMES):
		var state: Dictionary = Rules.new_game(game_index * 7919 + 17)
		var attempts: int = 0
		while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP and attempts < ATTEMPT_CAP:
			attempts += 1
			rng = Rules.xorshift(rng)
			var result: Dictionary = Rules.apply_move(state, Rules.SWIPE_DIRECTIONS[rng % 4])
			if bool(result["changed"]):
				state = result["state"]
		if bool(state["over"]):
			over_count += 1
		lengths.append(int(state["moves"]))
	lengths.sort()
	return {"lengths": lengths, "over": over_count}


func _greedy_policy() -> Dictionary:
	var lengths: Array = []
	var over_count: int = 0
	var wins: int = 0
	for game_index in range(GAMES):
		var state: Dictionary = Rules.new_game(game_index * 7919 + 17)
		while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP:
			var best: Dictionary = _best_move(state)
			if best.is_empty():
				break
			state = best["state"]
			expect(not Rules.canonical(state).is_empty(), "greedy state is valid after a move")
		if bool(state["over"]):
			over_count += 1
		if bool(state["won"]):
			wins += 1
		lengths.append(int(state["moves"]))
	lengths.sort()
	return {"lengths": lengths, "over": over_count, "wins": wins}


## The best changing move by the score above, or {} when no move changes the board.
func _best_move(state: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = -INF
	var before: String = JSON.stringify(state)
	for direction in GREEDY_ORDER:
		var result: Dictionary = Rules.apply_move(state, direction)
		expect(JSON.stringify(state) == before, "apply_move leaves its input unchanged")
		if not bool(result["changed"]):
			continue
		var next: Dictionary = result["state"]
		var gained: int = int(next["score"]) - int(state["score"])
		var score: float = float(gained + 10 * _empty_cells(next["grid"]) + 3 * int(next["max_tier"]))
		if bool(next["over"]):
			score -= 1000.0
		if score > best_score:
			best_score = score
			best = {"direction": direction, "state": next}
	return best


func _empty_cells(grid: Array) -> int:
	var count: int = 0
	for cell in grid:
		if cell == null:
			count += 1
	return count
