extends SceneTree
## Greedy and random policy simulations over the same 200 seeds as test_sim.gd.
## Measurement only: this script never changes game rules.
##
## The greedy policy is OPTIMISTIC: its one-ply look-ahead calls the real move
## function, so it can see the seeded spawn that follows each candidate swipe.
## Score of a candidate: points gained + 10 x empty cells - 15 x Patrols
## on the board (heat term: Patrols are what a run loses to), minus 1000 when
## the result is game over. Ties keep the earlier swipe in the order up, left,
## right, down. The random policy is test_sim.gd's policy, seeded per game.
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")
const GAMES: int = 200
const MOVE_CAP: int = 2000
const GAME_OVER_PENALTY: int = 1000
const PATROL_PENALTY: int = 15
const EMPTY_BONUS: int = 10
const TIE_ORDER: Array = ["up", "left", "right", "down"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func count_of(cells: Array, code: int) -> int:
	var n: int = 0
	for v in cells:
		if int(v) == code:
			n += 1
	return n


func empty_cells(cells: Array) -> int:
	return count_of(cells, Catalog.EMPTY)


## One-ply score of a candidate result (higher is better).
func score_result(before: Dictionary, after: Dictionary) -> int:
	var s: int = int(after["score"]) - int(before["score"])
	s += EMPTY_BONUS * empty_cells(after["cells"])
	s -= PATROL_PENALTY * count_of(after["cells"], Catalog.PATROL)
	if bool(after["over"]):
		s -= GAME_OVER_PENALTY
	return s


## The best changing swipe by greedy score, or {} when no swipe changes the board.
func greedy_move(state: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score: int = 0
	for dir in TIE_ORDER:
		var result: Dictionary = Rules.apply_move(state, {"dir": dir})
		if not Rules.changed(state, result):
			continue
		var s: int = score_result(state, result)
		if best.is_empty() or s > best_score:
			best = result
			best_score = s
	return best


func check_state(state: Dictionary, label: String) -> void:
	expect(Rules.is_valid(state), label + ": state validates")


func play_greedy(game_index: int) -> Dictionary:
	var label: String = "greedy game %d" % game_index
	var state: Dictionary = Rules.new_game(1000 + game_index * 7919, {})
	check_state(state, label)
	while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP:
		var next: Dictionary = greedy_move(state)
		if next.is_empty():
			expect(bool(state["over"]), label + ": no changing swipe means game over")
			break
		check_state(next, label)
		if int(next["moves"]) % 10 == 0:
			expect(Rules.same(Rules.undo(next), state), label + ": undo restores the previous state")
		state = next
	return {"moves": int(state["moves"]), "score": int(state["score"]), "over": bool(state["over"])}


func play_random(game_index: int) -> Dictionary:
	var label: String = "random game %d" % game_index
	var dirs: Array = ["up", "down", "left", "right"]
	var policy: RandomNumberGenerator = RandomNumberGenerator.new()
	policy.seed = game_index + 1
	var state: Dictionary = Rules.new_game(1000 + (game_index - 1) * 7919, {})
	check_state(state, label)
	var attempts: int = 0
	while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP and attempts < 100000:
		attempts += 1
		var next: Dictionary = Rules.apply_move(state, {"dir": dirs[policy.randi() % 4]})
		if not Rules.changed(state, next):
			continue
		check_state(next, label)
		state = next
	return {"moves": int(state["moves"]), "score": int(state["score"]), "over": bool(state["over"])}


func summarize(label: String, rows: Array) -> void:
	var moves: Array = []
	var scores: Array = []
	var mean: float = 0.0
	var game_overs: int = 0
	for row in rows:
		moves.append(int(row["moves"]))
		scores.append(int(row["score"]))
		mean += float(row["moves"])
		if bool(row["over"]):
			game_overs += 1
	moves.sort()
	scores.sort()
	mean /= float(rows.size())
	var mid: int = rows.size() / 2
	print("%s: median moves %.1f, mean %.1f, min %d, max %d, median score %d, game over %d of %d" % [
		label, float(moves[mid]), mean, moves[0], moves[moves.size() - 1], scores[mid], game_overs, rows.size()])


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	print("Note: the greedy policy is optimistic; its look-ahead sees the seeded spawn after each candidate swipe.")
	var greedy_rows: Array = []
	var random_rows: Array = []
	for g in range(GAMES):
		greedy_rows.append(play_greedy(g))
		random_rows.append(play_random(g + 1))
	summarize("Greedy", greedy_rows)
	summarize("Random", random_rows)
	print("GreedySim: %d checks, %d failures" % [checks, failures])
	print("GreedySim run time: %.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit(0 if failures == 0 else 1)
