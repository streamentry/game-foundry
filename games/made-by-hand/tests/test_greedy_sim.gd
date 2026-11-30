extends SceneTree
## Greedy and random policy simulations over the same 200 seeds as test_sim.gd.
## Measurement only: this script never changes game rules.
##
## The greedy policy is OPTIMISTIC: its one-ply look-ahead calls the real move
## function, so it sees the seeded spawn that follows each candidate swipe.
## Score of a candidate = points gained + 10 x empty cells - 1000 if the result
## is game over - 20 x Engagement Bait tiles on the result. The Bait term is the
## game-specific one: bait is immovable and blocks its line, so it is a cost
## beyond its one-time points. Ties keep the first direction in the order up,
## left, right, down. Each run is capped at 2000 changing moves.
const Rules = preload("res://scripts/rules.gd")

const GAMES: int = 200
const LIMIT: int = 2000
const GAME_OVER_PENALTY: int = 1000
const BAIT_TERM: int = 20
const EMPTY_BONUS: int = 10
const TIE_ORDER: Array = ["up", "left", "right", "down"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func score_result(before: Dictionary, result: Dictionary) -> int:
	var after: Dictionary = result["state"]
	var board: Array = after["board"]
	var empty: int = Rules.empty_cells(board).size()
	var bait: int = 0
	for tile in board:
		if tile != null and tile["kind"] == "bait":
			bait += 1
	var score: int = int(result["gained"]) + EMPTY_BONUS * empty - BAIT_TERM * bait
	if bool(after["over"]):
		score -= GAME_OVER_PENALTY
	return score


## Best changing swipe by one-ply score, or {} when no swipe changes the board.
func greedy_move(state: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score: int = 0
	for dir in TIE_ORDER:
		var result: Dictionary = Rules.apply_move(state, dir)
		if not bool(result["changed"]):
			continue
		var s: int = score_result(state, result)
		if best.is_empty() or s > best_score:
			best = result
			best_score = s
	return best


func check_step(before: Dictionary, after: Dictionary, label: String) -> void:
	expect(bool(after["changed"]), label + ": the chosen move changes the board")
	expect(Rules.valid_state(after["state"]), label + ": state stays valid after every move")
	expect(int(after["state"]["moves"]) == int(before["moves"]) + 1, label + ": one move advances the counter")


func play_greedy(seed_value: int) -> int:
	var label: String = "greedy game %d" % seed_value
	var state: Dictionary = Rules.new_game(seed_value)
	expect(Rules.valid_state(state), label + " starts valid")
	while not bool(state["over"]) and int(state["moves"]) < LIMIT:
		var result: Dictionary = greedy_move(state)
		if result.is_empty():
			expect(bool(state["over"]), label + ": no changing swipe means game over")
			break
		check_step(state, result, label)
		state = result["state"]
	return int(state["moves"])


## Same policy as test_sim.gd: a seeded RNG picks the first direction, then the
## first changing swipe in cycle order.
func play_random(policy: RandomNumberGenerator, seed_value: int) -> int:
	var state: Dictionary = Rules.new_game(seed_value)
	var steps: int = 0
	while not bool(state["over"]) and steps < LIMIT:
		var start: int = policy.randi() % Rules.DIRECTIONS.size()
		var applied: bool = false
		for k in range(Rules.DIRECTIONS.size()):
			var dir: String = Rules.DIRECTIONS[(start + k) % Rules.DIRECTIONS.size()]
			var result: Dictionary = Rules.apply_move(state, dir)
			if bool(result["changed"]):
				state = result["state"]
				applied = true
				break
		if not applied:
			break
		steps += 1
		expect(Rules.valid_state(state, false), "random game %d step %d is valid" % [seed_value, steps])
	return int(state["moves"])


func _initialize() -> void:
	var greedy_lengths: Array = []
	var random_lengths: Array = []
	var policy: RandomNumberGenerator = RandomNumberGenerator.new()
	policy.seed = 20261129
	for g in range(GAMES):
		greedy_lengths.append(play_greedy(1000 + g))
		random_lengths.append(play_random(policy, 1000 + g))
	print("Greedy: %s" % _summary(greedy_lengths))
	print("Random: %s" % _summary(random_lengths))
	print("GreedySim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _summary(values: Array) -> String:
	var sorted: Array = values.duplicate()
	sorted.sort()
	var n: int = sorted.size()
	var median: float = (float(sorted[n / 2 - 1]) + float(sorted[n / 2])) / 2.0
	return "median moves %.1f, min %d, max %d, games %d" % [median, sorted[0], sorted[n - 1], n]
