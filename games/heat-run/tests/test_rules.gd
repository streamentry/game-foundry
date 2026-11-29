extends SceneTree
## Heat Run rules: slide/merge semantics, heat, patrols, specials, spawns,
## game over, undo, immutability and determinism.
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Builds a 16-cell board from four rows.
func grid(rows: Array) -> Array:
	var out: Array = []
	for row in rows:
		out.append_array(row)
	return out


func empty_board() -> Array:
	return grid([[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])


## A playable state with exactly the given board, no history and no spawn.
func state_with(cells: Array, heat: int = 0, quiet: int = 0) -> Dictionary:
	var s: Dictionary = Rules.new_game(11, {"start_tiles": 1})
	s["cells"] = cells.duplicate()
	s["heat"] = heat
	s["quiet"] = quiet
	s["over"] = not Rules.has_legal_move(cells)
	s["history"] = []
	s["moves"] = 0
	s["score"] = 0
	return s


func count_codes(cells: Array, code: int) -> int:
	var n: int = 0
	for v in cells:
		if int(v) == code:
			n += 1
	return n


func count_tiles(cells: Array) -> int:
	var n: int = 0
	for v in cells:
		if int(v) != Catalog.EMPTY:
			n += 1
	return n


func _initialize() -> void:
	test_new_game()
	test_slide_semantics()
	test_merge_rules()
	test_crew_and_getaway()
	test_patrol_step()
	test_heat_and_decay()
	test_spawns()
	test_turn_flow()
	test_game_over()
	test_undo_and_immutability()
	test_determinism_and_validation()
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func test_new_game() -> void:
	var s: Dictionary = Rules.new_game(42, {})
	expect(s["cells"].size() == 16, "board has 16 cells")
	expect(count_tiles(s["cells"]) == 2, "default run starts with two tiles")
	expect(int(s["score"]) == 0 and int(s["moves"]) == 0 and int(s["heat"]) == 0, "fresh counters are zero")
	expect(bool(s["over"]) == false, "fresh run is not over")
	expect(int(s["rng"]) != 0, "rng is never zero")
	expect(Rules.is_valid(s), "fresh state validates")
	expect(Rules.same(s, Rules.new_game(42, {})), "same seed gives the same starting state")
	expect(not Rules.same(s, Rules.new_game(43, {})), "different seed gives a different start")
	expect(Rules.new_game(7, {"start_tiles": 16})["cells"].count(0) == 0, "start_tiles fills the board")
	expect(Rules.new_game(7, {"start_tiles": 999})["cells"].count(0) == 0, "start_tiles is clamped")


func test_slide_semantics() -> void:
	var r: Dictionary = Rules.slide_board(grid([[1, 1, 1, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(Rules.same(r["cells"], grid([[2, 1, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])),
		"[1,1,1,_] slides left to [2,1,_,_]")
	expect(int(r["score"]) == 4 and int(r["merges"]) == 1, "the pair merged once for 4 points")
	r = Rules.slide_board(grid([[2, 2, 2, 2], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(Rules.same(r["cells"], grid([[3, 3, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])),
		"[2,2,2,2] merges each pair once")
	r = Rules.slide_board(grid([[1, 1, 2, 2], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "right")
	expect(Rules.same(r["cells"], grid([[0, 0, 2, 3], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])),
		"right swipe merges from the leading edge")
	r = Rules.slide_board(grid([[1, 2, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(not bool(r["changed"]), "two different tiles already packed do not change")
	r = Rules.slide_board(grid([[1, 2, 3, 4], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(not bool(r["changed"]), "full bumping row is not a change")
	r = Rules.slide_board(grid([[0, 0, 0, 1], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(bool(r["changed"]) and r["cells"][0] == 1, "a lone tile slides to the edge")
	var column: Array = empty_board()
	column[0] = 1
	column[4] = 1
	r = Rules.slide_board(column, "down")
	expect(int(r["cells"][12]) == 2 and count_tiles(r["cells"]) == 1, "vertical down slide merges a column")
	r = Rules.slide_board(column, "up")
	expect(int(r["cells"][0]) == 2 and count_tiles(r["cells"]) == 1, "vertical up slide merges toward the top")
	r = Rules.slide_board(grid([[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "sideways")
	expect(not bool(r["changed"]), "unknown direction changes nothing")


func test_merge_rules() -> void:
	var r: Dictionary = Rules.slide_board(grid([[8, 8, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(not bool(r["changed"]), "tier 8 never merges")
	r = Rules.slide_board(grid([[3, 3, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(r["heat"]) == 1 and bool(r["tier4"]), "tier 4 merge adds 1 heat")
	r = Rules.slide_board(grid([[4, 4, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(r["heat"]) == 2, "tier 5 merge adds 2 heat")
	r = Rules.slide_board(grid([[6, 6, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(r["heat"]) == 4, "tier 7 merge adds 4 heat")
	r = Rules.slide_board(grid([[7, 7, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(r["heat"]) == 5 and int(r["cells"][0]) == 8, "tier 8 merge adds 5 heat")
	expect(int(r["score"]) == 256, "tier 8 creation scores 2^8")
	r = Rules.slide_board(grid([[2, 2, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(r["heat"]) == 0 and not bool(r["tier4"]), "tier 3 merge adds no heat")
	r = Rules.slide_board(grid([[3, 3, 4, 4], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(r["heat"]) == 3 and int(r["merges"]) == 2, "two merges in one row both count (1 + 2 heat)")


func test_crew_and_getaway() -> void:
	var crew: Array = grid([[22, 23, 0, 20], [0, 0, 0, 20], [0, 0, 0, 0], [0, 0, 0, 0]])
	var r: Dictionary = Rules.slide_board(crew, "left")
	expect(int(r["crews"]) == 1, "driver and planner meeting form a crew")
	expect(int(r["cells"][0]) == 0 and int(r["cells"][1]) == 0, "crew leaves the board")
	expect(int(r["cells"][3]) == 0 and int(r["cells"][7]) == 20, "crew clears its row only, not the next row")
	expect(int(r["patrol_clears"]) == 1 and int(r["score"]) == 100, "crew scores 100 per patrol in its row")
	var same_kind: Array = grid([[22, 22, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])
	r = Rules.slide_board(same_kind, "left")
	expect(int(r["crews"]) == 0 and Rules.same(r["cells"], same_kind), "two drivers bump and do not form a crew")
	var hit: Array = grid([[0, 21, 0, 20], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])
	r = Rules.slide_board(hit, "right")
	expect(int(r["getaways"]) == 1, "getaway car sliding into a patrol collides")
	expect(int(r["cells"][1]) == 0 and int(r["cells"][3]) == 0, "both getaway and patrol are removed")
	expect(int(r["score"]) == 50, "getaway collision scores 50")
	var lone: Array = grid([[0, 21, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])
	r = Rules.slide_board(lone, "right")
	expect(int(r["getaways"]) == 0 and int(r["cells"][3]) == 21, "getaway without a patrol just slides")


func test_patrol_step() -> void:
	var p: Dictionary = Rules.patrol_step(grid([[0, 0, 0, 0], [20, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(p["cells"][5]) == 20 and int(p["cells"][4]) == 0, "patrol steps opposite a left swipe, to the right")
	p = Rules.patrol_step(grid([[20, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "up")
	expect(int(p["cells"][4]) == 20, "patrol steps down after an up swipe")
	p = Rules.patrol_step(grid([[20, 20, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(Rules.same(p["cells"], grid([[20, 0, 20, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])),
		"patrols step in reading order and the first is blocked by the second")
	expect(int(p["moved"]) == 1, "exactly one patrol moved")
	p = Rules.patrol_step(grid([[20, 5, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(p["cells"][0]) == 20 and int(p["cells"][1]) == 3 and int(p["busts"]) == 1,
		"patrol busts a tier 5 job down to tier 3 and stays put")
	p = Rules.patrol_step(grid([[20, 3, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(p["cells"][1]) == 1, "tier 3 busted to tier 1")
	p = Rules.patrol_step(grid([[20, 2, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(p["cells"][1]) == 0 and int(p["removed"]) == 1, "tier 2 bust removes the job")
	p = Rules.patrol_step(grid([[20, 1, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(p["cells"][1]) == 0, "tier 1 bust removes the job")
	p = Rules.patrol_step(grid([[20, 21, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(p["cells"][0]) == 20 and int(p["cells"][1]) == 21, "a special tile blocks a patrol")
	p = Rules.patrol_step(grid([[0, 0, 0, 20], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), "left")
	expect(int(p["cells"][3]) == 20 and int(p["moved"]) == 0, "a patrol at the wall cannot step off board")
	var wall: Array = grid([[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])
	wall[5] = 20
	wall[6] = 20
	p = Rules.patrol_step(wall, "left")
	expect(int(p["cells"][5]) == 20 and int(p["cells"][7]) == 20 and int(p["cells"][8]) == 0 and int(p["moved"]) == 1,
		"patrol pair: the blocked one stays, the free one steps once, no double step")
	var patrol_row: Array = grid([[0, 20, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])
	var after: Dictionary = Rules.slide_board(patrol_row, "left")
	expect(int(after["cells"][1]) == 20 and not bool(after["changed"]), "patrol is a wall for the slide")


func test_heat_and_decay() -> void:
	var hot: Dictionary = state_with(grid([[3, 3, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), 4, 0)
	var next: Dictionary = Rules.apply_move(hot, {"dir": "left"})
	expect(Rules.changed(hot, next), "tier 4 merge is a changing move")
	expect(int(next["heat"]) == 0, "heat 5 spends 5 and the meter returns to 0")
	expect(count_codes(next["cells"], Catalog.PATROL) == 1, "reaching 5 heat rolls one patrol onto the board")
	expect(int(next["quiet"]) == 0, "tier 4 merge resets the quiet counter")
	var cool: Dictionary = state_with(grid([[0, 1, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), 2, 7)
	next = Rules.apply_move(cool, {"dir": "left"})
	expect(int(next["heat"]) == 1 and int(next["quiet"]) == 0, "8 quiet moves in a row cool heat by 1")
	expect(Rules.normalize(Rules.apply_move(cool, {"dir": "left"})).is_empty() == false, "cooling result validates")
	var warm: Dictionary = state_with(grid([[0, 1, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), 2, 3)
	next = Rules.apply_move(warm, {"dir": "left"})
	expect(int(next["heat"]) == 2 and int(next["quiet"]) == 4, "quiet move counts without cooling early")
	var zero: Dictionary = state_with(grid([[0, 1, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), 0, 7)
	next = Rules.apply_move(zero, {"dir": "left"})
	expect(int(next["heat"]) == 0 and int(next["quiet"]) == 0, "cooling never goes below 0")
	var low: Dictionary = state_with(grid([[2, 2, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]), 4, 0)
	next = Rules.apply_move(low, {"dir": "left"})
	expect(int(next["heat"]) == 4 and count_codes(next["cells"], Catalog.PATROL) == 0,
		"a tier 3 merge at heat 4 adds no heat and no patrol")


func placed_code(s: Dictionary) -> int:
	var t: Dictionary = Rules.spawn_one(s)
	for i in range(16):
		if int(t["cells"][i]) != int(s["cells"][i]):
			return int(t["cells"][i])
	return -1


func rng_for(n: int) -> int:
	var v: int = (n * 2654435761 + 12345) & Rules.SEED_MASK
	return v if v != 0 else 1


func test_spawns() -> void:
	var samples: int = 4000
	var calm: Dictionary = {}
	var ordinary: Dictionary = {Catalog.PICKPOCKET: 0, Catalog.SMASH: 0}
	for n in range(samples):
		calm = state_with(empty_board(), 0, 0)
		calm["rng"] = rng_for(n)
		var code: int = placed_code(calm)
		ordinary[code] = int(ordinary.get(code, 0)) + 1
	expect(int(ordinary.get(Catalog.GETAWAY, 0)) + int(ordinary.get(Catalog.DRIVER, 0)) == 0,
		"no specials spawn without a patrol or heat")
	var smash_share: float = float(ordinary[Catalog.SMASH]) / float(samples)
	expect(absf(smash_share - 0.10) < 0.02, "smash and grab is about 10%% of ordinary spawns, got %.3f" % smash_share)
	var patrol_board: Array = empty_board()
	patrol_board[0] = Catalog.PATROL
	var hot: Dictionary = {}
	var counts: Dictionary = {Catalog.GETAWAY: 0, Catalog.DRIVER: 0, Catalog.PLANNER: 0}
	for n in range(samples):
		hot = state_with(patrol_board, 3, 0)
		hot["rng"] = rng_for(n + 777)
		var code: int = placed_code(hot)
		if counts.has(code):
			counts[code] = int(counts[code]) + 1
	var getaway: float = float(counts[Catalog.GETAWAY]) / float(samples)
	var driver: float = float(counts[Catalog.DRIVER]) / float(samples)
	var planner: float = float(counts[Catalog.PLANNER]) / float(samples)
	expect(absf(getaway - 0.08) < 0.02, "getaway car is about 8%% of spawns while a patrol exists, got %.3f" % getaway)
	expect(absf(driver - 0.04) < 0.02, "driver is about 4%% of spawns at heat 3+, got %.3f" % driver)
	expect(absf(planner - 0.04) < 0.02, "planner is about 4%% of spawns at heat 3+, got %.3f" % planner)
	var cool: Dictionary = {}
	var leaked: int = 0
	for n in range(500):
		cool = state_with(empty_board(), 2, 0)
		cool["rng"] = rng_for(n)
		var code2: int = placed_code(cool)
		if code2 == Catalog.DRIVER or code2 == Catalog.PLANNER or code2 == Catalog.GETAWAY:
			leaked += 1
	expect(leaked == 0, "heat 2 with no patrol spawns no specials")


func test_turn_flow() -> void:
	var base: Dictionary = state_with(grid([[0, 1, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]))
	var moved: Dictionary = Rules.apply_move(base, {"dir": "left"})
	expect(Rules.changed(base, moved) and int(moved["moves"]) == 1, "changing move increments moves")
	expect(count_tiles(moved["cells"]) == 2, "changing move spawns exactly one tile")
	expect(int(moved["score"]) == 0 and moved["history"].size() == 1, "one snapshot is recorded per changing move")
	expect(str(moved["note"]).length() > 0, "every move writes a note")
	var stuck: Dictionary = state_with(grid([[1, 2, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]))
	var noop: Dictionary = Rules.apply_move(stuck, {"dir": "left"})
	expect(not Rules.changed(stuck, noop) and Rules.same(stuck, noop), "no-change move returns an identical state")
	expect(count_tiles(noop["cells"]) == 2, "no-change move spawns nothing")
	var bad: Dictionary = Rules.apply_move(stuck, {"dir": "diagonal"})
	expect(Rules.same(stuck, bad), "unknown move is ignored")
	var with_patrol: Dictionary = state_with(grid([[20, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]))
	var stuck_patrol: Dictionary = Rules.apply_move(with_patrol, {"dir": "left"})
	expect(Rules.same(with_patrol, stuck_patrol), "a patrol alone does not make a changing move")


func test_game_over() -> void:
	var checker: Array = grid([[1, 2, 1, 2], [2, 1, 2, 1], [1, 2, 1, 2], [2, 1, 2, 1]])
	expect(not Rules.has_legal_move(checker), "full board with no merges and no slides is game over")
	var over: Dictionary = state_with(checker)
	expect(bool(over["over"]), "state_with marks a dead board as over")
	var after: Dictionary = Rules.apply_move(over, {"dir": "left"})
	expect(Rules.same(over, after), "game-over state ignores moves")
	var almost: Array = checker.duplicate()
	almost[15] = 0
	expect(Rules.has_legal_move(almost), "one gap leaves a legal move")
	var pair: Array = checker.duplicate()
	pair[0] = 1
	pair[1] = 1
	expect(Rules.has_legal_move(pair), "an equal adjacent pair is a legal move")
	var hot_full: Array = grid([[7, 7, 6, 5], [1, 2, 3, 4], [4, 3, 2, 1], [5, 6, 7, 8]])
	expect(Rules.has_legal_move(hot_full), "equal tiers 7 and 7 still merge on a full board")


func test_undo_and_immutability() -> void:
	var start: Dictionary = Rules.new_game(31, {})
	var before_json: String = JSON.stringify(start)
	var one: Dictionary = Rules.apply_move(start, {"dir": "left"})
	expect(JSON.stringify(start) == before_json, "apply_move leaves its input unchanged")
	var two: Dictionary = Rules.apply_move(one, {"dir": "up"})
	var back: Dictionary = Rules.undo(two)
	expect(Rules.same(back, one), "undo restores the whole previous state")
	expect(Rules.same(Rules.undo(back), start), "two undos restore the start")
	expect(Rules.same(Rules.undo(start), start), "undo on an empty history changes nothing")
	var redo: Dictionary = Rules.apply_move(back, {"dir": "up"})
	expect(Rules.same(redo, two), "replaying after undo gives the same board (rng restored)")
	var board_in: Array = grid([[1, 1, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])
	var snapshot: String = JSON.stringify(board_in)
	Rules.slide_board(board_in, "left")
	expect(JSON.stringify(board_in) == snapshot, "slide_board does not mutate its cells argument")
	var first_undo_input: String = JSON.stringify(two)
	Rules.undo(two)
	expect(JSON.stringify(two) == first_undo_input, "undo does not mutate its input")


func test_determinism_and_validation() -> void:
	var a: Dictionary = Rules.new_game(2026, {})
	var b: Dictionary = Rules.new_game(2026, {})
	var policy_a: RandomNumberGenerator = RandomNumberGenerator.new()
	policy_a.seed = 99
	var policy_b: RandomNumberGenerator = RandomNumberGenerator.new()
	policy_b.seed = 99
	var dirs: Array = ["up", "down", "left", "right"]
	for i in range(60):
		if bool(a["over"]):
			break
		a = Rules.apply_move(a, {"dir": dirs[policy_a.randi() % 4]})
		b = Rules.apply_move(b, {"dir": dirs[policy_b.randi() % 4]})
	expect(Rules.same(a, b), "same seed and same moves give the same state")
	expect(Rules.is_valid(a), "played state stays valid")
	var parsed: Variant = JSON.parse_string(JSON.stringify(a))
	var normal: Dictionary = Rules.normalize(parsed)
	expect(not normal.is_empty() and Rules.same(normal, a), "JSON round trip normalizes to the same state")
	var tampered: Dictionary = (parsed as Dictionary).duplicate(true)
	tampered["over"] = not bool(tampered["over"])
	expect(Rules.normalize(tampered).is_empty(), "flipped game-over flag is rejected")
	tampered = (parsed as Dictionary).duplicate(true)
	tampered["heat"] = 5
	expect(Rules.normalize(tampered).is_empty(), "heat 5 at rest is rejected")
	tampered = (parsed as Dictionary).duplicate(true)
	tampered["cells"] = (tampered["cells"] as Array).slice(0, 15)
	expect(Rules.normalize(tampered).is_empty(), "short board is rejected")
	tampered = (parsed as Dictionary).duplicate(true)
	tampered["cells"][0] = 9
	expect(Rules.normalize(tampered).is_empty(), "code 9 is rejected")
	tampered = (parsed as Dictionary).duplicate(true)
	tampered["cells"][0] = 1.5
	expect(Rules.normalize(tampered).is_empty(), "fractional tile is rejected")
	tampered = (parsed as Dictionary).duplicate(true)
	tampered["rng"] = 0
	expect(Rules.normalize(tampered).is_empty(), "zero rng is rejected")
	tampered = (parsed as Dictionary).duplicate(true)
	tampered["note"] = "x".repeat(300)
	expect(Rules.normalize(tampered).is_empty(), "oversized note is rejected")
	tampered = (parsed as Dictionary).duplicate(true)
	tampered["moves"] = int(tampered["moves"]) + 1
	expect(Rules.normalize(tampered).is_empty(), "moves that disagree with history are rejected")
	tampered = (parsed as Dictionary).duplicate(true)
	tampered["history"] = "nope"
	expect(Rules.normalize(tampered).is_empty(), "history of the wrong type is rejected")
	expect(Rules.normalize("garbage").is_empty() and Rules.normalize(null).is_empty(), "non-dictionary input is rejected")
	var snapshot_with_history: Dictionary = (parsed as Dictionary).duplicate(true)
	if not (snapshot_with_history["history"] as Array).is_empty():
		(snapshot_with_history["history"][0] as Dictionary)["history"] = []
		expect(Rules.normalize(snapshot_with_history).is_empty(), "snapshot carrying its own history is rejected")
