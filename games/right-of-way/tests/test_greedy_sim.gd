extends SceneTree
## Greedy and random policy simulations over the same 200 seeds as test_sim.gd.
## Measurement only: this script never changes game rules. It fails only when a
## state is invalid or a chosen move does not behave as the rules say.
##
## The greedy policy is OPTIMISTIC: its one-ply look-ahead calls the real
## apply_move, so it sees the seeded spawn that follows each candidate swipe.
##
## Score of a candidate (higher is better), a sum of four terms:
##   + points gained by the swipe (the merges it made)
##   + 10 per empty cell on the resulting board
##   + 5 per "live pair": a vehicle and an equal-tier neighbour next to it along
##     the vehicle's own axis (H counts left and right, V up and down, F all four).
##     Such a pair can merge on a later swipe, so it is a chance kept open.
##   - 1000 if the result is game over
## Ties go to the earliest candidate in the order up, left, right, down (strict >).
const Rules = preload("res://scripts/rules.gd")

const GAMES: int = 200
const MOVE_CAP: int = 2000
const GAME_OVER_PENALTY: int = 1000
const EMPTY_CELL_WEIGHT: int = 10
const LIVE_PAIR_WEIGHT: int = 5
const TIE_ORDER: Array = ["up", "left", "right", "down"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func empty_cells(state: Dictionary) -> int:
	var n: int = 0
	for c in state["cells"]:
		if c == null:
			n += 1
	return n


func live_pairs(state: Dictionary) -> int:
	var cells: Array = state["cells"]
	var count: int = 0
	for i in Rules.CELLS:
		var t: Variant = cells[i]
		if t == null or t["kind"] != "vehicle":
			continue
		var row: int = i / Rules.SIZE
		var col: int = i % Rules.SIZE
		var axis: String = str(t["axis"])
		var offsets: Array = []
		if axis == "H" or axis == "F":
			offsets.append(Vector2i(0, -1))
			offsets.append(Vector2i(0, 1))
		if axis == "V" or axis == "F":
			offsets.append(Vector2i(-1, 0))
			offsets.append(Vector2i(1, 0))
		for off in offsets:
			var r: int = row + off.x
			var c: int = col + off.y
			if r < 0 or r >= Rules.SIZE or c < 0 or c >= Rules.SIZE:
				continue
			var other: Variant = cells[r * Rules.SIZE + c]
			if other != null and other["kind"] == "vehicle" and int(other["tier"]) == int(t["tier"]):
				count += 1
	return count


## One-ply score of a candidate result. Higher is better.
func score_result(before: Dictionary, after: Dictionary) -> int:
	var s: int = int(after["score"]) - int(before["score"])
	s += EMPTY_CELL_WEIGHT * empty_cells(after)
	s += LIVE_PAIR_WEIGHT * live_pairs(after)
	if bool(after["over"]):
		s -= GAME_OVER_PENALTY
	return s


## Best changing swipe by greedy score, or {} when no swipe changes the board.
func greedy_move(state: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score: int = 0
	for direction in TIE_ORDER:
		var result: Dictionary = Rules.apply_move(state, direction)
		if not bool(result["changed"]):
			continue
		var s: int = score_result(state, result)
		if best.is_empty() or s > best_score:
			best = result
			best_score = s
	return best


func _tiles(state: Dictionary) -> int:
	var n: int = 0
	for c in state["cells"]:
		if c != null:
			n += 1
	return n


func highest_tier(state: Dictionary) -> int:
	var best: int = 0
	for c in state["cells"]:
		if c != null:
			best = maxi(best, int(c["tier"]))
	return best


## Validity checks shared by both policies, on every step.
func check_step(before: Dictionary, after: Dictionary, label: String) -> void:
	expect(bool(after["changed"]), label + ": the chosen swipe changes the board")
	expect(Rules.valid_state(after), label + ": state stays valid after every swipe")
	expect(int(after["moves"]) == int(before["moves"]) + 1, label + ": a changing swipe counts one move")
	expect(bool(after["over"]) == (not Rules.has_legal_move(after)), label + ": game-over flag matches the rules")
	# A swipe spawns at most one tile; merges and overrides only ever remove tiles.
	expect(_tiles(after) <= _tiles(before) + 1, label + ": a swipe gains at most one tile")


func play_greedy(seed_value: int) -> Dictionary:
	var label: String = "greedy game %d" % seed_value
	var state: Dictionary = Rules.new_game(seed_value)
	expect(Rules.valid_state(state), label + " starts valid")
	var peak: int = highest_tier(state)
	while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP:
		var nxt: Dictionary = greedy_move(state)
		if nxt.is_empty():
			expect(not Rules.has_legal_move(state), label + ": no changing swipe means game over")
			break
		check_step(state, nxt, label)
		state = nxt
		peak = maxi(peak, highest_tier(state))
	return _outcome(state, peak)


## Seeded random policy: a uniformly random changing swipe, from the same seeds.
func play_random(seed_value: int) -> Dictionary:
	var label: String = "random game %d" % seed_value
	var policy := RandomNumberGenerator.new()
	policy.seed = seed_value
	var state: Dictionary = Rules.new_game(seed_value)
	expect(Rules.valid_state(state), label + " starts valid")
	var peak: int = highest_tier(state)
	while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP:
		var legal: Array = Rules.legal_moves(state)
		if legal.is_empty():
			expect(not Rules.has_legal_move(state), label + ": no changing swipe means game over")
			break
		var nxt: Dictionary = Rules.apply_move(state, str(legal[policy.randi_range(0, legal.size() - 1)]))
		check_step(state, nxt, label)
		state = nxt
		peak = maxi(peak, highest_tier(state))
	return _outcome(state, peak)


func _outcome(state: Dictionary, peak: int) -> Dictionary:
	return {
		"moves": int(state["moves"]), "score": int(state["score"]),
		"tier": peak, "capped": not bool(state["over"]),
	}


func summarize(label: String, rows: Array) -> void:
	var moves: Array = []
	var scores: Array = []
	var tiers: Array = []
	var mean: float = 0.0
	var capped: int = 0
	for row in rows:
		moves.append(int(row["moves"]))
		scores.append(int(row["score"]))
		tiers.append(int(row["tier"]))
		mean += float(row["moves"])
		if bool(row["capped"]):
			capped += 1
	moves.sort()
	scores.sort()
	tiers.sort()
	mean /= float(rows.size())
	var mid: int = rows.size() / 2
	print("%s: median moves %.1f, mean %.1f, min %d, max %d, median score %d, median best tier %d, capped %d" % [
		label, float(moves[mid]), mean, moves[0], moves[moves.size() - 1],
		scores[mid], tiers[mid], capped,
	])


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	print("Note: the greedy policy is optimistic; its look-ahead sees the seeded spawn after each candidate swipe.")
	var greedy_rows: Array = []
	var random_rows: Array = []
	for g in range(GAMES):
		var seed_value: int = 1000 + g * 7919
		greedy_rows.append(play_greedy(seed_value))
		random_rows.append(play_random(seed_value))
	summarize("Greedy", greedy_rows)
	summarize("Random", random_rows)
	print("GreedySim: %d checks, %d failures" % [checks, failures])
	print("GreedySim run time: %.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit(0 if failures == 0 else 1)
