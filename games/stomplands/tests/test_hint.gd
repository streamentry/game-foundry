extends SceneTree
## Hint suggestions for Stomplands (scripts/hint.gd). Prints "Hint: N checks, M failures".
const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Hint = preload("res://scripts/hint.gd")

const SEEDS: int = 200
const MEASURE_GAMES: int = 100
const MOVE_CAP: int = 2000
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func idx(r: int, c: int) -> int:
	return r * 5 + c


func cells(pairs: Dictionary) -> Array:
	var out: Array = []
	out.resize(Codes.CELLS)
	out.fill(Codes.EMPTY)
	for key in pairs.keys():
		out[int(key)] = int(pairs[key])
	return out


func _initialize() -> void:
	_check_over_states()
	_check_seeded_states()
	_check_hut_merge()
	_check_skyscraper_hatch()
	_measure_policies()
	print("Hint: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_over_states() -> void:
	var flagged: Dictionary = Rules.new_game(7)
	flagged["over"] = true
	expect(Hint.suggest(flagged).is_empty(), "a state flagged as game over gets no hint")
	var pairs: Dictionary = {}
	for r in range(5):
		for c in range(5):
			pairs[idx(r, c)] = 1 if (r + c) % 2 == 0 else 2
	var full: Dictionary = Rules.custom(cells(pairs))
	expect(bool(full["over"]) and Hint.suggest(full).is_empty(), "a full board with no merges gets no hint")


func _check_seeded_states() -> void:
	for seed_value in range(1, SEEDS + 1):
		var st: Dictionary = Rules.new_game(seed_value)
		for i in range(seed_value % 40):
			if bool(st["over"]):
				break
			st = Rules.apply_move(st, Codes.DIRS[i % 4])
		if bool(st["over"]):
			continue
		var label: String = "seed %d" % seed_value
		var before: Dictionary = st.duplicate(true)
		var hint: Dictionary = Hint.suggest(st)
		expect(not hint.is_empty(), label + ": a live board gets a hint")
		if hint.is_empty():
			continue
		var dir: String = String(hint["dir"])
		expect(Codes.DIRS.has(dir), label + ": hint direction is a valid swipe")
		expect(bool(Rules.apply_move(st, dir)["changed"]), label + ": the hinted swipe changes the board")
		expect(st == before, label + ": suggest does not mutate its input")
		expect(Hint.suggest(st) == hint, label + ": suggest is deterministic")
		var reason: String = String(hint["reason"])
		expect(reason.begins_with("Try ") and reason.ends_with("."), label + ": reason has the Try form")


func _check_hut_merge() -> void:
	var huts: Dictionary = Rules.custom(cells({idx(0, 0): 1, idx(0, 1): 1}))
	var hint: Dictionary = Hint.suggest(huts)
	var dir: String = String(hint.get("dir", ""))
	expect(dir == "left" or dir == "right", "two Huts in row 0 are hinted as a row merge")
	expect(String(hint.get("reason", "")).contains("two Huts merge"), "the Hut merge reason names Huts")


func _check_skyscraper_hatch() -> void:
	var pair: Dictionary = Rules.custom(cells({0: 5, 1: 5}))
	var hint: Dictionary = Hint.suggest(pair)
	expect(String(hint.get("reason", "")).contains("hatches"), "a Skyscraper pair hatch is named in the reason")


func _measure_policies() -> void:
	var hint_scores: Array = []
	var random_scores: Array = []
	for game in range(MEASURE_GAMES):
		var seed_value: int = 1 + game
		hint_scores.append(_play_hint(seed_value))
		random_scores.append(_play_random(seed_value))
	var hint_median: float = _median(hint_scores)
	var random_median: float = _median(random_scores)
	print("hint median score %.1f, random median score %.1f" % [hint_median, random_median])
	expect(hint_median >= random_median, "the hint policy's median score is at least the random median")


## Follows suggest() until game over, a dead end or the move cap. Returns the score.
func _play_hint(seed_value: int) -> int:
	var st: Dictionary = Rules.new_game(seed_value)
	while not bool(st["over"]) and int(st["moves"]) < MOVE_CAP:
		var hint: Dictionary = Hint.suggest(st)
		if hint.is_empty():
			break
		var moved: Dictionary = Rules.apply_move(st, String(hint["dir"]))
		if not bool(moved["changed"]):
			break
		st = moved
	return int(st["score"])


## Tries the swipes in a seeded random order and takes the first that changes the board.
func _play_random(seed_value: int) -> int:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var st: Dictionary = Rules.new_game(seed_value)
	while not bool(st["over"]) and int(st["moves"]) < MOVE_CAP:
		var order: Array = Codes.DIRS.duplicate()
		for i in range(order.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var tmp: Variant = order[i]
			order[i] = order[j]
			order[j] = tmp
		var moved: Dictionary = {}
		for dir in order:
			var candidate: Dictionary = Rules.apply_move(st, String(dir))
			if bool(candidate["changed"]):
				moved = candidate
				break
		if moved.is_empty():
			break
		st = moved
	return int(st["score"])


func _median(values: Array) -> float:
	var ordered: Array = values.duplicate()
	ordered.sort()
	var n: int = ordered.size()
	return (float(ordered[n / 2 - 1]) + float(ordered[n / 2])) / 2.0
