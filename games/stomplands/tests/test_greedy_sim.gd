extends SceneTree
## Greedy and random policy simulations over the same 200 seeds as test_sim.gd.
## Measurement only: this script never changes the rules.
##
## The greedy policy is OPTIMISTIC: its one-ply look-ahead calls the real move
## function, so it sees the seeded spawn that follows each candidate swipe.
## Score of a candidate = points gained + 10 x empty cells - 1000 if the result is
## game over - 8 x Rubble count (the game-specific term: Rubble blocks Giants).
## Ties keep the earliest direction in the order up, left, right, down.
const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Giants = preload("res://scripts/giants.gd")
const Prng = preload("res://scripts/prng.gd")

const GAMES: int = 200
const MOVE_CAP: int = 2000
const GAME_OVER_PENALTY: int = 1000
const EMPTY_BONUS: int = 10
const RUBBLE_PENALTY: int = 8
const TIE_ORDER: Array = ["up", "left", "right", "down"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## Returns "" when the state is valid, otherwise a description of the problem.
func invalid_reason(st: Dictionary) -> String:
	var cells: Array = st["cells"]
	if cells.size() != Codes.CELLS:
		return "cell count"
	for v in cells:
		if int(v) < 0 or int(v) > Codes.RUBBLE:
			return "cell code %d" % int(v)
	var taken: Dictionary = {}
	var players: int = 0
	for g: Dictionary in st["giants"]:
		var r: int = int(g["r"])
		var c: int = int(g["c"])
		if r < 0 or c < 0 or r > Giants.LAST_ANCHOR or c > Giants.LAST_ANCHOR:
			return "footprint out of bounds"
		if not bool(g["wild"]):
			players += 1
		for f in Giants.footprint(r, c):
			if taken.has(f):
				return "overlapping footprints"
			if int(cells[f]) != Codes.EMPTY:
				return "giant on top of a cell"
			taken[f] = true
	if players > 1:
		return "more than one player Giant"
	if players > 0 and int(st["hatch_move"]) < 0:
		return "player Giant without hatch"
	return ""


func empty_cells(st: Dictionary) -> int:
	var owners: Dictionary = Giants.occupancy(st["giants"])
	var n: int = 0
	var cells: Array = st["cells"]
	for i in range(Codes.CELLS):
		if int(cells[i]) == Codes.EMPTY and not owners.has(i):
			n += 1
	return n


func rubble_count(st: Dictionary) -> int:
	var n: int = 0
	for v in st["cells"]:
		if int(v) == Codes.RUBBLE:
			n += 1
	return n


func score_result(before: Dictionary, after: Dictionary) -> int:
	var s: int = int(after["score"]) - int(before["score"])
	s += EMPTY_BONUS * empty_cells(after)
	s -= RUBBLE_PENALTY * rubble_count(after)
	if bool(after["over"]):
		s -= GAME_OVER_PENALTY
	return s


## Best changing swipe by the greedy score, or {} when no swipe changes the board.
func greedy_move(st: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score: int = 0
	for dir in TIE_ORDER:
		var result: Dictionary = Rules.apply_move(st, dir)
		if not bool(result["changed"]):
			continue
		var s: int = score_result(st, result)
		if best.is_empty() or s > best_score:
			best = result
			best_score = s
	return best


func highest_tier(st: Dictionary) -> int:
	var best: int = 0
	for v in st["cells"]:
		if Codes.is_building(int(v)):
			best = maxi(best, int(v))
	return best


func play_greedy(seed_value: int) -> Dictionary:
	var label: String = "greedy game %d" % seed_value
	var st: Dictionary = Rules.new_game(seed_value)
	expect(invalid_reason(st) == "", label + " starts valid")
	var peak: int = highest_tier(st)
	while not bool(st["over"]) and int(st["moves"]) < MOVE_CAP:
		var nxt: Dictionary = greedy_move(st)
		if nxt.is_empty():
			expect(Rules.is_over(st), label + ": no changing swipe means game over")
			break
		var reason: String = invalid_reason(nxt)
		expect(reason == "", label + ": valid after move %d (%s)" % [int(nxt["moves"]), reason])
		st = nxt
		peak = maxi(peak, highest_tier(st))
	return {"moves": int(st["moves"]), "score": int(st["score"]), "tier": peak,
		"hatched": int(st["hatch_move"]) >= 0, "capped": not bool(st["over"])}


## Same policy as test_sim.gd: seeded random swipe order, first changing swipe wins.
func play_random(seed_value: int) -> Dictionary:
	var label: String = "random game %d" % seed_value
	var policy: Dictionary = {"rng": Prng.seed_value(seed_value + 99)}
	var st: Dictionary = Rules.new_game(seed_value)
	var peak: int = highest_tier(st)
	while not bool(st["over"]) and int(st["moves"]) < MOVE_CAP:
		var order: Array = Codes.DIRS.duplicate()
		for i in range(order.size() - 1, 0, -1):
			var j: int = Prng.below(policy, i + 1)
			var tmp: Variant = order[i]
			order[i] = order[j]
			order[j] = tmp
		var nxt: Dictionary = {}
		for dir in order:
			var candidate: Dictionary = Rules.apply_move(st, String(dir))
			if bool(candidate["changed"]):
				nxt = candidate
				break
		if nxt.is_empty():
			expect(Rules.is_over(st), label + ": no changing swipe means game over")
			break
		var reason: String = invalid_reason(nxt)
		expect(reason == "", label + ": valid after move %d (%s)" % [int(nxt["moves"]), reason])
		st = nxt
		peak = maxi(peak, highest_tier(st))
	return {"moves": int(st["moves"]), "score": int(st["score"]), "tier": peak,
		"hatched": int(st["hatch_move"]) >= 0, "capped": not bool(st["over"])}


func summarize(label: String, results: Array) -> void:
	var lengths: Array = []
	var hatched: int = 0
	var capped: int = 0
	var total: int = 0
	var best_tier: int = 0
	for r: Dictionary in results:
		lengths.append(int(r["moves"]))
		total += int(r["moves"])
		best_tier = maxi(best_tier, int(r["tier"]))
		if bool(r["hatched"]):
			hatched += 1
		if bool(r["capped"]):
			capped += 1
	lengths.sort()
	var median: float = float(lengths[GAMES / 2 - 1] + lengths[GAMES / 2]) / 2.0
	print("%s: median moves %.1f, mean %.1f, min %d, max %d, games that hatched a Giant %d of %d, capped %d, highest building tier %d" % [
		label, median, float(total) / float(GAMES), int(lengths[0]), int(lengths[GAMES - 1]),
		hatched, GAMES, capped, best_tier])


func _initialize() -> void:
	var greedy: Array = []
	var random: Array = []
	for game_index in range(GAMES):
		var seed_value: int = 1000 + game_index * 7919
		greedy.append(play_greedy(seed_value))
		random.append(play_random(seed_value))
	summarize("Greedy", greedy)
	summarize("Random", random)
	expect(greedy.size() == GAMES and random.size() == GAMES, "every seed produced a game")
	print("GreedySim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
