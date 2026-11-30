extends SceneTree
## Greedy and random policy simulations over the same 200 seeds as test_sim.gd (1000 + g).
## Measurement only: this script never changes game rules.
##
## The greedy policy is OPTIMISTIC: its one-ply look-ahead calls the real move function, so it
## sees the seeded spawn that follows each candidate. Score of a candidate = points gained
## + 10 x empty cells - 20 x Debris cells - 1000 if the result is game over.
## Ties keep the earliest candidate in the order up, left, right, down.
const Rules = preload("res://scripts/rules.gd")
const GAMES: int = 200
const SEED_BASE: int = 1000
## Cap on moves per game. Greedy games end well before it on the shipped rule, so the cap count is the signal.
const MOVE_CAP: int = 2000
const EMPTY_BONUS: int = 10
const DEBRIS_PENALTY: int = 20
const GAME_OVER_PENALTY: int = 1000
const TIE_ORDER: Array = ["up", "left", "right", "down"]
var checks: int = 0
var failures: int = 0
var stalled: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func empty_cells(state: Dictionary) -> int:
	var n: int = 0
	for v in state["cells"]:
		if int(v) == Rules.EMPTY:
			n += 1
	return n


## One-ply score of a candidate result (higher is better).
func score_result(after: Dictionary) -> int:
	var s: int = int(after["last_gain"]) + EMPTY_BONUS * empty_cells(after)
	s -= DEBRIS_PENALTY * Rules.debris_count(after)
	if bool(after["over"]):
		s -= GAME_OVER_PENALTY
	return s


## Best changing move by greedy score, or {} when no move changes the board.
func greedy_move(state: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score: int = 0
	for dir in TIE_ORDER:
		var result: Dictionary = Rules.apply_move(state, dir)
		if not bool(result["last_changed"]):
			continue
		var s: int = score_result(result)
		if best.is_empty() or s > best_score:
			best = result
			best_score = s
	return best


## Invariants checked after every accepted move, for both policies.
func check_step(before: Dictionary, after: Dictionary, label: String) -> void:
	expect(bool(after["last_changed"]), label + ": an accepted move changes the board")
	expect(Rules.is_valid(after), label + ": state stays valid after every move")
	expect(int(after["moves"]) == int(before["moves"]) + 1, label + ": a changing move counts once")
	expect(bool(after["over"]) == Rules.is_over(after["cells"], int(after["fuel"])), label + ": the game-over flag matches the rules")


func play_greedy(seed_value: int) -> Dictionary:
	var label: String = "greedy game %d" % seed_value
	var state: Dictionary = Rules.new_game(seed_value)
	expect(Rules.is_valid(state), label + " starts valid")
	while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP:
		var nxt: Dictionary = greedy_move(state)
		if nxt.is_empty():
			stalled += 1
			break
		check_step(state, nxt, label)
		state = nxt
	return {"moves": int(state["moves"]), "score": int(state["score"]),
		"capped": not bool(state["over"]) and int(state["moves"]) >= MOVE_CAP}


## Same rules as test_sim.gd, with a seeded policy RNG so the numbers reproduce run to run.
func play_random(seed_value: int) -> Dictionary:
	var label: String = "random game %d" % seed_value
	var policy := RandomNumberGenerator.new()
	policy.seed = seed_value
	var state: Dictionary = Rules.new_game(seed_value)
	while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP:
		var legal: Array = Rules.legal_moves(state["cells"], int(state["fuel"]))
		if legal.is_empty():
			stalled += 1
			break
		var nxt: Dictionary = Rules.apply_move(state, String(legal[policy.randi() % legal.size()]))
		check_step(state, nxt, label)
		state = nxt
	return {"moves": int(state["moves"]), "score": int(state["score"]),
		"capped": not bool(state["over"]) and int(state["moves"]) >= MOVE_CAP}


func summarize(label: String, rows: Array) -> void:
	var moves: Array = []
	var scores: Array = []
	var mean: float = 0.0
	var capped: int = 0
	for row in rows:
		moves.append(int(row["moves"]))
		scores.append(int(row["score"]))
		mean += float(row["moves"])
		if bool(row["capped"]):
			capped += 1
	moves.sort()
	scores.sort()
	mean /= float(rows.size())
	var mid: int = rows.size() / 2
	print("%s: median moves %.1f, mean %.1f, min %d, max %d, median score %d, capped %d" % [
		label, float(moves[mid]), mean, moves[0], moves[moves.size() - 1], scores[mid], capped])


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	print("Note: the greedy policy is optimistic; its look-ahead sees the seeded spawn after each candidate move.")
	var greedy_rows: Array = []
	var random_rows: Array = []
	for g in GAMES:
		greedy_rows.append(play_greedy(SEED_BASE + g))
		random_rows.append(play_random(SEED_BASE + g))
	summarize("Greedy", greedy_rows)
	summarize("Random", random_rows)
	print("GreedySim: stalled without a changing move %d (not a failure)" % stalled)
	print("GreedySim: %d checks, %d failures" % [checks, failures])
	print("GreedySim run time: %.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit(0 if failures == 0 else 1)
