extends SceneTree
## Hint checks for Cutting Room: Rules.hint picks a real merge, ranks results
## by tier, a recipe before a Montage, a cut to black last, stays deterministic
## and never changes its input.
const Rules = preload("res://scripts/rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func empty_board() -> Array:
	var board: Array = []
	for i in range(Rules.CELLS):
		board.append("")
	return board


## Board with the given ids in the first cells, the rest empty.
func line(ids: Array) -> Array:
	var board: Array = empty_board()
	for i in range(ids.size()):
		board[i] = str(ids[i])
	return board


## Board with the given ids placed at the start of each row (row r = cells 4r..4r+3).
func rows(row_ids: Array) -> Array:
	var board: Array = empty_board()
	for r in range(row_ids.size()):
		var ids: Array = row_ids[r]
		for c in range(ids.size()):
			board[r * Rules.SIZE + c] = str(ids[c])
	return board


func _initialize() -> void:
	_check_empty()
	_check_simple_recipe()
	_check_vertical_only()
	_check_montage_and_recipe()
	_check_tier_preference()
	_check_two_montages()
	_check_montage_beats_blackout()
	_check_input_untouched()
	_check_random_boards()
	print("test_hint: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_empty() -> void:
	expect(Rules.hint(empty_board()).is_empty(), "an empty board has no hint")
	expect(Rules.hint(line(["setup"])).is_empty(), "a lone beat has no hint")
	expect(Rules.hint(line(["setup", "hero"])).is_empty(), "two unrelated beats have no hint")


func _check_simple_recipe() -> void:
	var h: Dictionary = Rules.hint(line(["setup", "payoff"]))
	expect(str(h.get("direction", "")) == "left", "setup meets payoff by swiping left")
	expect(str(h.get("result", "")) == "plot_twist", "setup and payoff make a plot twist")
	expect(str(h.get("a", "")) == "setup" and str(h.get("b", "")) == "payoff", "a and b are in leading-edge order")


func _check_vertical_only() -> void:
	# A vertical pair merges both up and down; up comes first in direction order.
	var board: Array = rows([["setup"], ["payoff"]])
	var h: Dictionary = Rules.hint(board)
	expect(str(h.get("direction", "")) == "up", "a vertical pair is found by swiping up")
	expect(str(h.get("result", "")) == "plot_twist", "the vertical pair makes a plot twist")
	expect(Rules.slide_board(board, str(h["direction"]))["merges"] > 0, "the vertical hint really merges")


func _check_montage_and_recipe() -> void:
	# Left: row 0 makes a Montage, row 2 makes a Reveal. The recipe wins.
	var board: Array = rows([["chase", "chase"], [], ["clue", "mystery"]])
	var h: Dictionary = Rules.hint(board)
	expect(str(h.get("result", "")) == "reveal", "a recipe beats a Montage on the same board")
	expect(str(h.get("a", "")) == "clue" and str(h.get("b", "")) == "mystery", "the recipe pair is named")
	var only_montage: Dictionary = Rules.hint(rows([["chase", "chase"]]))
	expect(str(only_montage.get("result", "")) == "montage", "two identical beats alone make a Montage hint")


func _check_tier_preference() -> void:
	# Left in row 0 makes a tier-2 plot twist (earlier in direction order);
	# left in row 2 makes a tier-3 mind-bender, which must win.
	var board: Array = rows([["setup", "payoff"], [], ["plot_twist", "reveal"]])
	var h: Dictionary = Rules.hint(board)
	expect(str(h.get("result", "")) == "mind_bender", "a tier-3 recipe beats a tier-2 recipe")
	expect(str(h.get("a", "")) == "plot_twist" and str(h.get("b", "")) == "reveal", "the tier-3 pair is named")


func _check_two_montages() -> void:
	var h: Dictionary = Rules.hint(line(["montage", "montage"]))
	expect(not h.is_empty(), "two montages give a hint")
	expect(str(h.get("result", "x")) == "", "two montages cut to black (empty result)")
	expect(str(h.get("direction", "")) == "left", "two montages are cut by swiping left")
	expect(str(h.get("a", "")) == "montage" and str(h.get("b", "")) == "montage", "the blackout pair is two montages")


func _check_montage_beats_blackout() -> void:
	# A cut to black ranks lowest, so a Montage elsewhere is the hint.
	var board: Array = rows([["montage", "montage"], ["hero", "hero"]])
	var h: Dictionary = Rules.hint(board)
	expect(str(h.get("result", "")) == Rules.MONTAGE, "a Montage beats a cut to black")
	expect(str(h.get("a", "")) == "hero", "the Montage hint names the base beat")


func _check_input_untouched() -> void:
	var board: Array = rows([["setup", "payoff"], [], ["plot_twist", "reveal"]])
	var copy: Array = board.duplicate()
	var first: Dictionary = Rules.hint(board)
	expect(board == copy, "hint does not change its input board")
	expect(Rules.hint(board) == first, "hint is deterministic on the same board")


func _check_random_boards() -> void:
	var with_hint: int = 0
	for seed_value in range(1, 501):
		var state: Dictionary = Rules.new_game(seed_value)
		for _move in range(seed_value % 20):
			var moved: bool = false
			for direction in Rules.DIRECTIONS:
				var after: Dictionary = Rules.apply_move(state, str(direction))
				if bool(after["changed"]):
					state = after
					moved = true
					break
			if not moved:
				break
		var board: Array = state["board"]
		var h: Dictionary = Rules.hint(board)
		if h.is_empty():
			for direction in Rules.DIRECTIONS:
				expect(Rules.slide_board(board, str(direction))["merges"] == 0,
					"seed %d: no hint but %s merges" % [seed_value, direction])
		else:
			with_hint += 1
			expect(Rules.DIRECTIONS.has(str(h["direction"])), "seed %d: hint direction is known" % seed_value)
			expect(Rules.slide_board(board, str(h["direction"]))["merges"] > 0,
				"seed %d: hinted swipe really merges" % seed_value)
		expect(Rules.hint(board) == h, "seed %d: hint is deterministic" % seed_value)
	expect(with_hint > 0, "some seeded mid-game boards have a hint")
	print("test_hint: %d of 500 seeded boards had a hint" % with_hint)
