extends SceneTree
## Greedy versus random policy simulation: the same 200 seeds, validity check
## and random policy as test_sim.gd. Measurement only; it never changes rules.
## The greedy policy is OPTIMISTIC: its one-ply look-ahead applies the real
## seeded spawn, so it sees the tile that a player could not know in advance.
const Rules = preload("res://scripts/rules.gd")
const Poster = preload("res://scripts/poster.gd")
const GAMES: int = 200
const MOVE_CAP: int = 2000
## Tie-break order for the greedy policy; the first best candidate wins.
const TIE_ORDER: Array = ["up", "left", "right", "down"]
const W_POINTS: int = 1
const W_EMPTY: int = 10
const W_RECIPE: int = 6
const W_LOOSE: int = 3
const GAME_OVER_PENALTY: int = 1000
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func valid_state(state: Dictionary) -> bool:
	var board: Array = state["board"]
	if board.size() != Rules.CELLS:
		return false
	for id in board:
		if str(id) != "" and not Rules.is_tile(str(id)):
			return false
	if bool(state["over"]) == Rules.has_move(board):
		return false
	return int(state["rng"]) >= 1 and int(state["score"]) >= 0


## Orthogonally adjacent pairs of non-empty tiles that form a recipe. Each
## unordered pair is counted once (right neighbour and down neighbour only).
func recipe_pairs(board: Array) -> int:
	var n: int = 0
	for y in range(Rules.SIZE):
		for x in range(Rules.SIZE):
			var i: int = y * Rules.SIZE + x
			var a: String = str(board[i])
			if a == "":
				continue
			if x + 1 < Rules.SIZE:
				var right: String = str(board[i + 1])
				if right != "" and Rules.recipe(a, right) != "":
					n += 1
			if y + 1 < Rules.SIZE:
				var down: String = str(board[i + Rules.SIZE])
				if down != "" and Rules.recipe(a, down) != "":
					n += 1
	return n


## One-ply score of a candidate result: points gained, empty cells, recipe
## pairs and loose threads on the resulting (spawned) board, game over penalty.
func score_candidate(state: Dictionary, result: Dictionary) -> int:
	var board: Array = result["board"]
	var points: int = int(result["score"]) - int(state["score"])
	var s: int = W_POINTS * points \
		+ W_EMPTY * Rules.empty_cells(board).size() \
		+ W_RECIPE * recipe_pairs(board) \
		- W_LOOSE * Rules.loose_threads(board)
	if bool(result["over"]):
		s -= GAME_OVER_PENALTY
	return s


## Best changing direction by score; "" only if no swipe changes the board.
func greedy_direction(state: Dictionary) -> String:
	var best: String = ""
	var best_score: int = 0
	for direction in TIE_ORDER:
		var result: Dictionary = Rules.apply_move(state, str(direction))
		if not bool(result["changed"]):
			continue
		var s: int = score_candidate(state, result)
		if best == "" or s > best_score:
			best = str(direction)
			best_score = s
	return best


func run_policy(greedy: bool) -> Dictionary:
	var lengths: Array = []
	var scores: Array = []
	var star_counts: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	var games_at_tier: Dictionary = {3: 0, 4: 0, 5: 0}
	var best_tier: int = 0
	var ended: int = 0
	var capped: int = 0
	var merge_total: int = 0
	for g in range(GAMES):
		var state: Dictionary = Rules.new_game(1000 + g * 37)
		var policy_rng: int = Rules.seed_rng(9000 + g)
		var steps: int = 0
		var game_tier: int = 0
		while not bool(state["over"]) and steps < MOVE_CAP:
			var direction: String = ""
			if greedy:
				direction = greedy_direction(state)
			else:
				var options: Array = []
				for d in Rules.DIRECTIONS:
					if bool(Rules.apply_move(state, str(d))["changed"]):
						options.append(d)
				expect(not options.is_empty(), "a non-over state always has a move")
				var pick: Array = Rules.draw(policy_rng, options.size())
				policy_rng = int(pick[1])
				direction = str(options[int(pick[0])])
			expect(direction != "", "greedy finds a changing move in a non-over state")
			merge_total += int(Rules.slide_board(state["board"], direction)["merges"])
			state = Rules.apply_move(state, direction)
			expect(valid_state(state), "%s state valid after move %d of game %d" % ["greedy" if greedy else "random", steps + 1, g])
			for id in state["board"]:
				game_tier = maxi(game_tier, Rules.tier_of(str(id)))
			steps += 1
		best_tier = maxi(best_tier, game_tier)
		for t in [3, 4, 5]:
			if game_tier >= t:
				games_at_tier[t] = int(games_at_tier[t]) + 1
		if bool(state["over"]):
			ended += 1
		else:
			capped += 1
		lengths.append(steps)
		scores.append(int(state["score"]))
		var poster: Dictionary = Poster.make(state)
		var stars: int = int(poster["stars"])
		star_counts[stars] = int(star_counts[stars]) + 1
	lengths.sort()
	scores.sort()
	var total: int = 0
	for n in lengths:
		total += int(n)
	return {
		"median_moves": int(lengths[lengths.size() / 2]),
		"mean_moves": float(total) / float(GAMES),
		"min_moves": int(lengths[0]),
		"max_moves": int(lengths[lengths.size() - 1]),
		"median_score": int(scores[scores.size() / 2]),
		"best_tier": best_tier,
		"tier3": int(games_at_tier[3]),
		"tier4": int(games_at_tier[4]),
		"tier5": int(games_at_tier[5]),
		"stars": star_counts,
		"ended": ended,
		"capped": capped,
		"merges_per_game": float(merge_total) / float(GAMES),
	}


func format_line(label: String, s: Dictionary) -> String:
	var st: Dictionary = s["stars"]
	return "%s: median moves %d, mean %.1f, min %d, max %d, median score %d, highest tier reached %d (count of games reaching tier 3/4/5: %d/%d/%d), star distribution 1..5: %d/%d/%d/%d/%d, ended %d, capped %d, merges per game %.1f" % [
		label, int(s["median_moves"]), float(s["mean_moves"]), int(s["min_moves"]), int(s["max_moves"]),
		int(s["median_score"]), int(s["best_tier"]), int(s["tier3"]), int(s["tier4"]), int(s["tier5"]),
		int(st[1]), int(st[2]), int(st[3]), int(st[4]), int(st[5]),
		int(s["ended"]), int(s["capped"]), float(s["merges_per_game"]),
	]


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	print("Note: the greedy policy is optimistic; its look-ahead applies the real seeded spawn.")
	var greedy: Dictionary = run_policy(true)
	print(format_line("Greedy", greedy))
	var random: Dictionary = run_policy(false)
	print(format_line("Random", random))
	print("GreedySim: %d checks, %d failures" % [checks, failures])
	print("GreedySim: run time %.1f s" % [float(Time.get_ticks_msec() - started) / 1000.0])
	quit(0 if failures == 0 else 1)
