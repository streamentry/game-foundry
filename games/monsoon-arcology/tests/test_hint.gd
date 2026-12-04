extends SceneTree
## Tip checks: suggestion validity, determinism, immutability, a hand-built
## Heatwave choice, and a policy comparison on the same 200 seeds as test_sim.gd.
const Rules = preload("res://scripts/rules.gd")
const Climate = preload("res://scripts/climate.gd")
const Hint = preload("res://scripts/hint.gd")
const B = preload("res://tests/board_text.gd")
const RANDOM_STATES: int = 300
const GAMES: int = 200
const MOVE_CAP: int = 2000
const ATTEMPT_CAP: int = 20000
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_test_random_states()
	_test_heatwave_choice()
	_test_policy()
	print("Hint: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_random_states() -> void:
	var with_move: int = 0
	for i in range(RANDOM_STATES):
		var state: Dictionary = Rules.new_game(i * 7919 + 17)
		var random: RandomNumberGenerator = RandomNumberGenerator.new()
		random.seed = i
		var target: int = random.randi_range(0, 60)
		var attempts: int = 0
		while int(state["moves"]) < target and not bool(state["over"]) and attempts < ATTEMPT_CAP:
			attempts += 1
			var direction: String = Rules.SWIPE_DIRECTIONS[random.randi() % 4]
			var result: Dictionary = Rules.apply_move(state, direction)
			if bool(result["changed"]):
				state = result["state"]
		var snapshot: Dictionary = state.duplicate(true)
		var best: Dictionary = Hint.best_direction(state)
		expect(JSON.stringify(state) == JSON.stringify(snapshot), "best_direction leaves the state and rng unchanged (state %d)" % i)
		if Rules.has_legal_move(state) and not bool(state["over"]):
			with_move += 1
			expect(not best.is_empty(), "a tip exists when a move is legal (state %d)" % i)
			if best.is_empty():
				continue
			var chosen: String = str(best["direction"])
			expect(Rules.SWIPE_DIRECTIONS.has(chosen), "tip direction is a swipe direction (state %d)" % i)
			expect(bool(Rules.apply_move(state, chosen)["changed"]), "tip direction changes the board (state %d)" % i)
			expect(JSON.stringify(Hint.best_direction(state)) == JSON.stringify(best), "the same state gives the same tip (state %d)" % i)
			var reason: String = str(best["reason"])
			expect(reason.begins_with("Try ") and reason.ends_with("."), "reason starts with Try and ends with a period (state %d)" % i)
		else:
			expect(best.is_empty(), "no tip when no move changes the board or the game is over (state %d)" % i)
	expect(with_move > RANDOM_STATES / 2, "most sampled states have a legal move (%d of %d)" % [with_move, RANDOM_STATES])


func _test_heatwave_choice() -> void:
	# Top-row plant tier 3 at (0,0). Right would wilt it; Down moves it off the top row.
	var board: Array = B.grid(["3 . . .", ". . . .", ". . . .", "2 . . ."])
	var state: Dictionary = B.state_with(board, 15)
	expect(Climate.season_at(int(state["moves"])) == Climate.HEATWAVE, "move 15 is the Heatwave")
	expect(int(Rules.apply_move(state, "right")["events"]["wilted"]) == 1, "moving right wilts the top-row plant")
	expect(int(Rules.apply_move(state, "down")["events"]["wilted"]) == 0, "moving down wilts nothing")
	var tip: Dictionary = Hint.best_direction(state)
	expect(str(tip.get("direction", "")) == "down", "Heatwave tip picks the direction that does not wilt")
	var reason: String = str(tip.get("reason", ""))
	expect(reason.begins_with("Try Down: "), "Heatwave reason names the direction")
	expect(reason.contains("nothing wilts"), "Heatwave reason says nothing wilts")


func _test_policy() -> void:
	var lengths: Array = []
	var over_count: int = 0
	var unchanged: int = 0
	for game_index in range(GAMES):
		var state: Dictionary = Rules.new_game(game_index * 7919 + 17)
		var attempts: int = 0
		while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP and attempts < ATTEMPT_CAP:
			attempts += 1
			var tip: Dictionary = Hint.best_direction(state)
			if tip.is_empty():
				break
			var result: Dictionary = Rules.apply_move(state, str(tip["direction"]))
			if not bool(result["changed"]):
				unchanged += 1
				break
			state = result["state"]
		if bool(state["over"]):
			over_count += 1
		lengths.append(int(state["moves"]))
	expect(unchanged == 0, "every followed tip changes the board (%d did not)" % unchanged)
	lengths.sort()
	var median: float = float(lengths[GAMES / 2])
	print("Tip policy: median changing moves %.0f, min %d, max %d, game over %d of %d" % [median, lengths[0], lengths[GAMES - 1], over_count, GAMES])
	expect(median > 64.0, "tip-following median (%.0f) is above the random median of 64" % median)
