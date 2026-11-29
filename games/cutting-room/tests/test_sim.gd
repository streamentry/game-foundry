extends SceneTree
## Seeded random-policy simulation: 200 games, each ends at game over or after
## 2000 moves. Checks every intermediate state for validity and prints the
## median run length, merge counts and the star distribution of the posters.
const Rules = preload("res://scripts/rules.gd")
const Poster = preload("res://scripts/poster.gd")
const GAMES: int = 200
const MOVE_CAP: int = 2000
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


func _initialize() -> void:
	var lengths: Array = []
	var star_counts: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	var merge_total: int = 0
	var ended: int = 0
	var capped: int = 0
	var best_tier: int = 0
	var scores: Array = []
	var genres: Dictionary = {}
	for g in range(GAMES):
		var state: Dictionary = Rules.new_game(1000 + g * 37)
		var policy_rng: int = Rules.seed_rng(9000 + g)
		var merges_here: int = 0
		var last_score: int = 0
		var steps: int = 0
		while not bool(state["over"]) and steps < MOVE_CAP:
			var options: Array = []
			for direction in Rules.DIRECTIONS:
				if bool(Rules.apply_move(state, str(direction))["changed"]):
					options.append(direction)
			expect(not options.is_empty(), "a non-over state always has a move")
			var pick: Array = Rules.draw(policy_rng, options.size())
			policy_rng = int(pick[1])
			var direction: String = str(options[int(pick[0])])
			var slid: Dictionary = Rules.slide_board(state["board"], direction)
			merges_here += int(slid["merges"])
			state = Rules.apply_move(state, direction)
			expect(valid_state(state), "state valid after move %d of game %d" % [steps + 1, g])
			expect(int(state["score"]) >= last_score, "score never falls")
			last_score = int(state["score"])
			for id in state["board"]:
				if str(id) != "":
					best_tier = maxi(best_tier, Rules.tier_of(str(id)))
			steps += 1
		if bool(state["over"]):
			ended += 1
		else:
			capped += 1
		lengths.append(steps)
		merge_total += merges_here
		scores.append(int(state["score"]))
		var poster: Dictionary = Poster.make(state)
		star_counts[int(poster["stars"])] = int(star_counts[int(poster["stars"])]) + 1
		genres[str(poster["genre"])] = int(genres.get(str(poster["genre"]), 0)) + 1
	lengths.sort()
	scores.sort()
	var median: int = int(lengths[lengths.size() / 2])
	var median_score: int = int(scores[scores.size() / 2])
	expect(ended + capped == GAMES, "every game is accounted for")
	expect(ended >= GAMES - 2, "almost every game reaches game over within the cap, got %d" % ended)
	expect(best_tier >= 2, "games reach at least tier 2")
	print("Sim: %d games, %d ended by game over, %d hit the %d-move cap" % [GAMES, ended, capped, MOVE_CAP])
	print("Sim: median moves %d (min %d, max %d), median score %d" % [median, lengths[0], lengths[lengths.size() - 1], median_score])
	print("Sim: total merges %d, average %.1f per game, highest tier seen %d" % [merge_total, float(merge_total) / float(GAMES), best_tier])
	print("Sim: star distribution 1-5 stars: %d / %d / %d / %d / %d" % [star_counts[1], star_counts[2], star_counts[3], star_counts[4], star_counts[5]])
	print("Sim: distinct genres %d" % genres.size())
	print("Sim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
