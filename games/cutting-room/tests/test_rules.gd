extends SceneTree
## Rule checks for Cutting Room: recipes, bumps, merge-once, scores, spawns,
## game over, immutability, determinism and undo.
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


func row0(a: String, b: String, c: String = "", d: String = "") -> Array:
	var board: Array = empty_board()
	board[0] = a
	board[1] = b
	board[2] = c
	board[3] = d
	return board


func state_with(board: Array, rng: int = 12345) -> Dictionary:
	return {"board": board, "score": 0, "moves": 0, "rng": rng, "over": not Rules.has_move(board),
		"history": [], "changed": false}


func count_tiles(board: Array) -> int:
	return Rules.CELLS - Rules.empty_cells(board).size()


func _initialize() -> void:
	_check_recipe_table()
	_check_recipes_both_orders()
	_check_bumps()
	_check_merge_once()
	_check_montage()
	_check_scores()
	_check_leading_edge_and_directions()
	_check_no_change_move()
	_check_spawns()
	_check_game_over()
	_check_immutability()
	_check_determinism()
	_check_undo()
	_check_json_safe()
	_check_made_cells()
	_check_made_property()
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_recipe_table() -> void:
	expect(Rules.RECIPES.size() == 12, "twelve recipes in the book")
	var seen: Dictionary = {}
	for key in Rules.RECIPES.keys():
		var parts: PackedStringArray = str(key).split("|")
		expect(parts.size() == 2, "recipe key has two ids: " + str(key))
		expect(Rules.pair_key(parts[0], parts[1]) == key, "recipe key is sorted: " + str(key))
		expect(Rules.is_tile(parts[0]) and Rules.is_tile(parts[1]), "recipe inputs are known tiles")
		var result: String = str(Rules.RECIPES[key])
		expect(Rules.is_tile(result), "recipe result is a known tile: " + result)
		expect(Rules.tier_of(result) == maxi(Rules.tier_of(parts[0]), Rules.tier_of(parts[1])) + 1,
			"recipe result is one tier above its inputs: " + str(key))
		seen[result] = true
	expect(seen.size() == 12, "each recipe yields a distinct result")
	expect(Rules.BASE_IDS.size() == 10, "ten base beats")
	for base in Rules.BASE_IDS:
		expect(Rules.recipe(base, str(Rules.PARTNER[base])) != "", "base beat pairs with its partner: " + base)
		expect(Rules.PARTNER[str(Rules.PARTNER[base])] == base, "partner is symmetric: " + base)
	expect(Rules.recipe("setup", "payoff") == "plot_twist", "Setup + Payoff makes Plot Twist")
	expect(Rules.recipe("payoff", "setup") == "plot_twist", "recipe lookup is order free")
	expect(Rules.recipe("setup", "setup") == "", "identical tiles have no recipe")
	expect(Rules.combine("setup", "setup") == "montage", "identical base beats combine into a Montage")
	expect(Rules.combine("plot_twist", "plot_twist") == "", "identical non-base tiles do not combine")


func _check_recipes_both_orders() -> void:
	for key in Rules.RECIPES.keys():
		var parts: PackedStringArray = str(key).split("|")
		var result: String = str(Rules.RECIPES[key])
		for order in [[parts[0], parts[1]], [parts[1], parts[0]]]:
			var slid: Dictionary = Rules.slide_board(row0(order[0], order[1]), "left")
			expect(str(slid["board"][0]) == result, "%s + %s -> %s when sliding left" % [order[0], order[1], result])
			expect(str(slid["board"][1]) == "" and int(slid["merges"]) == 1, "merge leaves one tile, one merge")
			var right: Dictionary = Rules.slide_board(row0(order[0], order[1]), "right")
			expect(str(right["board"][3]) == result, "%s + %s -> %s when sliding right" % [order[0], order[1], result])


func _check_bumps() -> void:
	var same: Dictionary = Rules.slide_board(row0("plot_twist", "plot_twist", "hero"), "left")
	expect(same["board"] == row0("plot_twist", "plot_twist", "hero"), "identical non-base tiles bump and stay")
	expect(int(same["gained"]) == 0 and int(same["merges"]) == 0, "identical non-base bump scores nothing")
	var pair: Dictionary = Rules.slide_board(row0("setup", "hero"), "left")
	expect(pair["board"] == row0("setup", "hero"), "non-recipe pair bumps")
	var chase: Dictionary = Rules.slide_board(row0("setup", "chase"), "left")
	expect(chase["board"] == row0("setup", "chase") and int(chase["merges"]) == 0, "chase does not match setup")
	var bump_then_match: Dictionary = Rules.slide_board(row0("hero", "setup", "payoff"), "left")
	expect(bump_then_match["board"] == row0("hero", "plot_twist"), "bumped tile does not block a later pair")


func _check_merge_once() -> void:
	var once: Dictionary = Rules.slide_board(row0("setup", "payoff", "payoff"), "left")
	expect(once["board"] == row0("plot_twist", "payoff"), "a merged tile does not merge again this move")
	var twice: Dictionary = Rules.slide_board(row0("setup", "payoff", "setup", "payoff"), "left")
	expect(twice["board"] == row0("plot_twist", "plot_twist") and int(twice["merges"]) == 2, "two separate merges in one slide")
	var tier3: Dictionary = Rules.slide_board(row0("setup", "payoff", "reveal"), "left")
	expect(tier3["board"] == row0("plot_twist", "reveal"), "a tier-2 result does not chain into a tier-3 in one move")


func _check_montage() -> void:
	expect(Rules.MONTAGE == "montage" and Rules.MONTAGE_SCORE == 5, "Montage id and score are 'montage' and 5")
	expect(Rules.is_tile("montage") and Rules.tier_of("montage") == 1, "Montage is a tier 1 tile")
	expect(not Rules.BASE_IDS.has("montage"), "Montage is not a base beat")
	expect(Rules.tags_of("montage").is_empty(), "Montage has no genre tags")
	expect(Rules.NAMES["montage"] == "Montage", "Montage has a display name")
	for base in Rules.BASE_IDS:
		var made: Dictionary = Rules.slide_board(row0(base, base), "left")
		expect(made["board"] == line(["montage"]), "two %s make a Montage sliding left" % base)
		expect(int(made["gained"]) == 5 and int(made["merges"]) == 1 and int(made["montages"]) == 1, "a Montage from %s scores 5 once" % base)
		var from_right: Dictionary = Rules.slide_board(row0(base, base), "right")
		expect(from_right["board"][3] == "montage", "two %s make a Montage sliding right" % base)
	var cut: Dictionary = Rules.slide_board(row0("montage", "montage"), "left")
	expect(cut["board"] == empty_board(), "two Montages cut to black and both leave the board")
	expect(int(cut["gained"]) == 5 and int(cut["merges"]) == 1 and int(cut["blackouts"]) == 1, "a cut to black scores 5 once")
	var cut_right: Dictionary = Rules.slide_board(row0("montage", "montage"), "right")
	expect(cut_right["board"] == empty_board(), "cut to black works sliding right")
	var compact: Dictionary = Rules.slide_board(row0("montage", "montage", "hero"), "left")
	expect(compact["board"] == line(["hero"]), "the line compacts past a cut, so the next beat slides left")
	var freed: Dictionary = Rules.slide_board(row0("montage", "montage", "setup", "setup"), "left")
	expect(freed["board"] == line(["montage"]), "a beat that slides into the freed space can merge in the same move")
	expect(int(freed["gained"]) == 10 and int(freed["merges"]) == 2, "cut plus a new Montage score 10")
	var chain: Dictionary = Rules.slide_board(row0("setup", "montage", "montage", "setup"), "left")
	expect(chain["board"] == line(["montage"]) and int(chain["gained"]) == 10, "after a cut the earlier beat can meet the next one in the same move")
	var four: Dictionary = Rules.slide_board(row0("setup", "setup", "setup", "setup"), "left")
	expect(four["board"] == row0("montage", "montage"), "four identical Setups make two Montages, not one that is cut at once")
	expect(int(four["merges"]) == 2 and int(four["montages"]) == 2 and int(four["blackouts"]) == 0, "four Setups score two Montages")
	var fresh: Dictionary = Rules.slide_board(row0("setup", "setup", "montage"), "left")
	expect(fresh["board"] == row0("montage", "montage") and int(fresh["blackouts"]) == 0, "a Montage made this move cannot be cut this move")
	for other in ["hero", "setup", "plot_twist", "mind_bender"]:
		var bump: Dictionary = Rules.slide_board(row0("montage", other), "left")
		expect(bump["board"] == row0("montage", other) and int(bump["merges"]) == 0, "Montage bumps with %s" % other)
		var reverse: Dictionary = Rules.slide_board(row0(other, "montage"), "left")
		expect(reverse["board"] == row0(other, "montage"), "%s bumps with a Montage" % other)
	expect(Rules.slide_board(row0("montage", "payoff"), "left")["merges"] == 0, "a Montage does not pair with a recipe partner")
	var twin: Dictionary = Rules.slide_board(row0("plot_twist", "plot_twist"), "left")
	expect(twin["board"] == row0("plot_twist", "plot_twist") and int(twin["merges"]) == 0, "identical Plot Twists still bump")
	expect(Rules.slide_board(row0("mind_bender", "mind_bender"), "left")["merges"] == 0, "identical Mind-Benders still bump")
	var spawned: Dictionary = {}
	for i in range(600):
		var placed: Dictionary = Rules.spawn(empty_board(), Rules.seed_rng(i * 131 + 7))
		spawned[str(placed["tile"])] = true
	expect(not spawned.has("montage"), "Montage is never spawned")
	expect(Rules.unpaired_bases(line(["montage"])).is_empty() and Rules.loose_threads(line(["montage"])) == 0, "Montage is never a loose thread")
	expect(Rules.is_tile("montage") and not Rules.is_tile("montag") and not Rules.is_tile("Montage"), "validation accepts only the exact id")


func _check_scores() -> void:
	expect(Rules.MERGE_SCORE[2] == 10 and Rules.MERGE_SCORE[3] == 40 and Rules.MERGE_SCORE[4] == 160 and Rules.MERGE_SCORE[5] == 640,
		"merge scores 10, 40, 160, 640")
	expect(int(Rules.slide_board(row0("setup", "payoff"), "left")["gained"]) == 10, "tier 2 merge scores 10")
	expect(int(Rules.slide_board(row0("plot_twist", "reveal"), "left")["gained"]) == 40, "tier 3 merge scores 40")
	expect(int(Rules.slide_board(row0("mind_bender", "heartbreaker"), "left")["gained"]) == 160, "tier 4 merge scores 160")
	expect(int(Rules.slide_board(row0("cult_classic", "blockbuster"), "left")["gained"]) == 640, "tier 5 merge scores 640")
	var state: Dictionary = state_with(row0("setup", "payoff", "chase", "explosion"))
	var next: Dictionary = Rules.apply_move(state, "left")
	expect(int(next["score"]) == 20, "two merges add to the run score")
	expect(int(next["moves"]) == 1, "a changing move counts once")


func _check_leading_edge_and_directions() -> void:
	var gap: Dictionary = Rules.slide_board(row0("setup", "", "payoff", ""), "left")
	expect(gap["board"] == row0("plot_twist", ""), "gap between a pair still merges")
	var up_board: Array = empty_board()
	up_board[4] = "setup"
	up_board[12] = "payoff"
	var up: Dictionary = Rules.slide_board(up_board, "up")
	expect(str(up["board"][0]) == "plot_twist" and int(up["merges"]) == 1, "up slide merges in column 0")
	var down: Dictionary = Rules.slide_board(up_board, "down")
	expect(str(down["board"][12]) == "plot_twist", "down slide merges at the bottom")
	var rank: Array = [Rules.slide_board(row0("hero", "", "", "setup"), "left")["board"][0],
		Rules.slide_board(row0("hero", "", "", "setup"), "right")["board"][3]]
	expect(rank[0] == "hero" and rank[1] == "setup", "slides go toward the swiped edge")


func _check_no_change_move() -> void:
	var board: Array = row0("setup", "hero")
	var state: Dictionary = state_with(board, 777)
	var next: Dictionary = Rules.apply_move(state, "left")
	expect(not bool(next["changed"]), "a move that changes nothing reports changed=false")
	expect(next["board"] == board and int(next["rng"]) == 777, "no-change move keeps board and rng")
	expect(int(next["moves"]) == 0 and count_tiles(next["board"]) == 2, "no-change move spawns nothing")
	expect(Rules.apply_move(state, "sideways")["changed"] == false, "unknown direction changes nothing")


func _check_spawns() -> void:
	var lone: Array = empty_board()
	lone[0] = "setup"
	var partners: int = 0
	var trials: int = 2000
	for i in range(trials):
		var placed: Dictionary = Rules.spawn(lone, Rules.seed_rng(i * 7919 + 1))
		if str(placed["tile"]) == "payoff":
			partners += 1
		expect(Rules.is_tile(str(placed["tile"])) and str(placed["board"][0]) == "setup", "spawn keeps the existing beat")
	var rate: float = float(partners) / float(trials)
	expect(rate > 0.40 and rate < 0.70, "about half of spawns partner the unpaired setup, got %.2f" % rate)
	var full: Array = empty_board()
	for i in range(Rules.CELLS):
		full[i] = "hero" if i % 2 == 0 else "setup"
	expect(Rules.spawn(full, 99)["board"] == full, "spawn into a full board changes nothing")
	var seeded: Dictionary = Rules.new_game(42)
	expect(count_tiles(seeded["board"]) == Rules.START_TILES, "new game starts with two beats")
	for id in seeded["board"]:
		if str(id) != "":
			expect(Rules.BASE_IDS.has(str(id)), "starting beats are base beats")


func _check_game_over() -> void:
	var stuck: Array = empty_board()
	var cycle: Array = ["setup", "hero", "chase", "romance"]
	for r in range(Rules.SIZE):
		for c in range(Rules.SIZE):
			stuck[r * Rules.SIZE + c] = cycle[(c + r) % 4]
	expect(not Rules.has_move(stuck), "full board of non-matching beats has no move")
	var state: Dictionary = state_with(stuck)
	expect(bool(state["over"]), "game over when no move changes the board")
	var next: Dictionary = Rules.apply_move(state, "up")
	expect(not bool(next["changed"]) and next["board"] == stuck, "no move is possible on a stuck board")
	var open: Array = stuck.duplicate()
	open[15] = ""
	expect(Rules.has_move(open), "an empty cell next to tiles gives a move")
	var fresh: Dictionary = Rules.new_game(5)
	expect(not bool(fresh["over"]), "a new game is not over")


func _check_immutability() -> void:
	var state: Dictionary = Rules.new_game(11)
	var before: Dictionary = state.duplicate(true)
	var next: Dictionary = Rules.apply_move(state, "left")
	expect(state == before, "apply_move leaves the input state untouched")
	var noop: Dictionary = Rules.apply_move(state, "sideways")
	expect(state == before and noop is Dictionary, "no-op also leaves the input untouched")
	var board_before: Array = (state["board"] as Array).duplicate()
	Rules.slide_board(state["board"], "right")
	expect(state["board"] == board_before, "slide_board does not mutate its board")
	next["board"][0] = "tampered"
	expect(state["board"] != next["board"], "returned boards are fresh copies")


func _check_determinism() -> void:
	var a: Dictionary = Rules.new_game(2026)
	var b: Dictionary = Rules.new_game(2026)
	expect(a == b, "same seed gives the same new game")
	var moves: Array = ["left", "up", "right", "down", "left", "up", "up", "left"]
	for direction in moves:
		a = Rules.apply_move(a, str(direction))
		b = Rules.apply_move(b, str(direction))
	expect(a == b, "same seed and moves give the same game")
	expect(Rules.new_game(1)["board"] != Rules.new_game(2)["board"] or Rules.new_game(3)["board"] != Rules.new_game(4)["board"],
		"different seeds usually differ")
	expect(Rules.seed_rng(0) != 0, "a zero seed still gives a live RNG")


## First direction in the list that changes the state, with its name.
func play_any(state: Dictionary, order: Array) -> Dictionary:
	for direction in order:
		var next: Dictionary = Rules.apply_move(state, str(direction))
		if bool(next["changed"]):
			next["_dir"] = str(direction)
			return next
	return state


func _check_undo() -> void:
	var start: Dictionary = Rules.new_game(77)
	var first: Dictionary = play_any(start, ["left", "up", "right", "down"])
	var second: Dictionary = play_any(first, ["right", "down", "left", "up"])
	expect(bool(first["changed"]) and bool(second["changed"]), "two changing moves are available for undo")
	var back_one: Dictionary = Rules.undo(second)
	expect(back_one["board"] == first["board"] and int(back_one["rng"]) == int(first["rng"]), "undo restores the board and RNG")
	expect(int(back_one["score"]) == int(first["score"]) and int(back_one["moves"]) == int(first["moves"]), "undo restores score and moves")
	var replay: Dictionary = Rules.apply_move(back_one, str(second["_dir"]))
	expect(replay["board"] == second["board"] and int(replay["rng"]) == int(second["rng"]), "after undo the same move spawns the same beat")
	var back_all: Dictionary = Rules.undo(Rules.undo(second))
	expect(back_all["board"] == start["board"] and int(back_all["moves"]) == 0, "unlimited undo returns to the start")
	expect(not bool(Rules.undo(back_all)["changed"]), "undo on the first state does nothing")


func _check_json_safe() -> void:
	var state: Dictionary = Rules.new_game(31337)
	state = Rules.apply_move(state, "left")
	state.erase("changed")
	var text: String = JSON.stringify(state)
	var parsed: Variant = JSON.parse_string(text)
	expect(typeof(parsed) == TYPE_DICTIONARY, "state survives JSON")
	expect((parsed["board"] as Array).size() == Rules.CELLS, "JSON board keeps 16 cells")
	expect(int(parsed["rng"]) == int(state["rng"]), "JSON keeps the RNG value")


## Board cells that a recipe or Montage filled, in each direction.
func _check_made_cells() -> void:
	var left: Dictionary = Rules.slide_board(row0("setup", "payoff"), "left")
	expect(left["made"] == [0], "made: setup + payoff sliding left fills cell 0")
	var right: Dictionary = Rules.slide_board(row0("setup", "payoff"), "right")
	expect(right["made"] == [3], "made: setup + payoff sliding right fills cell 3")
	var column: Array = empty_board()
	column[0] = "setup"
	column[4] = "payoff"
	expect(Rules.slide_board(column, "up")["made"] == [0], "made: column pair sliding up fills cell 0")
	var column_down: Array = empty_board()
	column_down[0] = "setup"
	column_down[4] = "payoff"
	expect(Rules.slide_board(column_down, "down")["made"] == [12], "made: column pair sliding down fills cell 12")
	var two: Dictionary = Rules.slide_board(row0("setup", "payoff", "setup", "payoff"), "left")
	expect(two["made"] == [0, 1], "made: two merges in one row list both cells in order")
	expect(Rules.slide_board(row0("montage", "montage"), "left")["made"] == [], "made: a cut to black fills nothing")
	var chain: Dictionary = Rules.slide_board(row0("setup", "montage", "montage", "setup"), "left")
	expect(chain["made"] == [0], "made: a Montage made after a cut is listed at its cell")
	expect(chain["board"] == line(["montage"]), "made: the chain board matches the Montage made after the cut")
	expect(Rules.slide_board(row0("setup", "hero"), "left")["made"] == [], "made: a no-merge row lists nothing")
	expect(Rules.slide_board(row0("setup", "payoff"), "sideways")["made"] == [], "made: a bad direction lists nothing")
	expect(Rules.slide_board(row0("setup", "montage"), "left")["made"] == [], "made: a bump lists nothing")


## Over many seeded mid-game boards, every direction: one made cell per merge that
## made a tile, and every listed cell holds a tile after the slide.
func _check_made_property() -> void:
	var bad: int = 0
	var listed: int = 0
	var checked: int = 0
	for seed_value in range(300):
		var state: Dictionary = Rules.new_game(seed_value * 97 + 13)
		var rng: int = Rules.seed_rng(seed_value + 1)
		for step in range(30):
			var board: Array = state["board"]
			for direction in Rules.DIRECTIONS:
				var slid: Dictionary = Rules.slide_board(board, str(direction))
				var made: Array = slid["made"]
				checked += 1
				listed += made.size()
				if made.size() != int(slid["merges"]) - int(slid["blackouts"]):
					bad += 1
				for index in made:
					if str(slid["board"][int(index)]) == "":
						bad += 1
				for n in range(made.size() - 1):
					if int(made[n]) >= int(made[n + 1]):
						bad += 1
			var pick: Array = Rules.draw(rng, 4)
			rng = int(pick[1])
			state = Rules.apply_move(state, str(Rules.DIRECTIONS[int(pick[0])]))
			if bool(state["over"]):
				break
	expect(bad == 0, "made matches merges minus blackouts on every seeded board, %d mismatches" % bad)
	expect(checked > 1000 and listed > 100, "made property ran over real boards, %d slides, %d cells" % [checked, listed])
