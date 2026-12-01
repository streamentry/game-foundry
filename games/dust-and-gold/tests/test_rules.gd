extends SceneTree
## Dust & Gold pure rules: board building, placement, ageing, beauty, lock, banking,
## sweeps, validation, hint thresholds and garden attempts. No scene or input.

const Rules = preload("res://scripts/dust_rules.gd")
const GardenRun = preload("res://scripts/garden_run.gd")
const Gardens = preload("res://scripts/gardens.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _snap(state: Variant) -> String:
	return JSON.stringify(state)


## An empty garden with the given shape and rules.
func _blank(width: int = 6, height: int = 6, dust_age: int = 6, lock: int = 18, kinds: Array = [1, 2, 3]) -> Dictionary:
	var layout: Dictionary = Rules.default_layout()
	layout["w"] = width
	layout["h"] = height
	layout["dust_age"] = dust_age
	layout["lock_dust"] = lock
	layout["kinds"] = kinds
	layout["holes"] = []
	var state: Dictionary = Rules.board_from_layout(layout, 0)
	for index in range(state["cells"].size()):
		state["cells"][index] = {"kind": Rules.EMPTY, "age": 0, "dust": false}
	return state


func _set_cell(state: Dictionary, index: int, kind: int, age: int) -> void:
	state["cells"][index] = {"kind": kind, "age": age, "dust": age >= int(state["dust_age"])}


func _first_open(state: Dictionary) -> int:
	for index in range(state["cells"].size()):
		var cell: Dictionary = state["cells"][index]
		if int(cell["kind"]) == Rules.EMPTY and not bool(cell["dust"]):
			return index
	return -1


## The run as JSON with its undo step removed, so two runs can be compared on play alone.
func _without_last(run: Dictionary) -> String:
	var plain: Dictionary = run.duplicate(true)
	plain.erase("last")
	return JSON.stringify(plain)


func _kind_for(turn: int) -> int:
	return Rules.STONE + (turn % 3)


func _tiles_board(age: int) -> Dictionary:
	var state: Dictionary = _blank()
	_set_cell(state, 0, Rules.STONE, age)
	_set_cell(state, 1, Rules.REED, age)
	_set_cell(state, 2, Rules.POOL, age)
	state["turn"] = 4
	return state


func _with_dust(count: int) -> Dictionary:
	var state: Dictionary = _blank()
	for index in range(count):
		_set_cell(state, index, Rules.STONE, int(state["dust_age"]))
	state["turn"] = 10
	return state


func _initialize() -> void:
	# Default board and determinism
	var board: Dictionary = Rules.new_board(7)
	expect(Rules.valid_board(board), "new board is valid")
	expect(board["cells"].size() == 36 and int(board["w"]) == 6, "default board is 6 by 6")
	expect(Rules.tile_count(board) == 2, "a new garden starts with exactly two tiles")
	expect(Rules.dust_count(board) == 0 and not Rules.is_locked(board), "a new garden is clear and unlocked")
	expect(_snap(Rules.new_board(7)) == _snap(board), "same seed gives the same board")
	expect(_snap(Rules.new_board(8)) != _snap(board), "different seed gives a different board")

	# Irregular layouts: holes never hold tiles, starters only on open squares
	var layout: Dictionary = Rules.default_layout()
	layout["w"] = 4
	layout["h"] = 4
	layout["holes"] = [0, 3, 12, 15]
	layout["kinds"] = [2, 3]
	layout["lock_dust"] = 6
	var holed: Dictionary = Rules.board_from_layout(layout, 5)
	expect(Rules.valid_board(holed), "a board with holes is valid")
	expect(int(holed["cells"][0]["kind"]) == Rules.VOID and int(holed["cells"][15]["kind"]) == Rules.VOID, "holes are void squares")
	expect(Rules.tile_count(holed) == 2, "holes do not count as tiles")
	var only_allowed: bool = true
	for cell in holed["cells"]:
		if Rules.is_tile_kind(int(cell["kind"])) and not Rules.kind_allowed(holed, int(cell["kind"])):
			only_allowed = false
	expect(only_allowed, "starter tiles use only the garden's allowed kinds")
	expect(Rules.layout_of(holed)["holes"] == [0, 3, 12, 15], "layout_of reports the holes")
	var refused_hole: Dictionary = Rules.place(holed, 0, Rules.REED)
	expect(not bool(refused_hole["ok"]), "a hole square refuses placement")

	# Placement: valid, pure and aging
	var open: int = _first_open(board)
	var before: String = _snap(board)
	var placed: Dictionary = Rules.place(board, open, Rules.REED)
	expect(bool(placed["ok"]), "placing on an open square succeeds")
	expect(_snap(board) == before, "a successful place leaves the input untouched")
	var after: Dictionary = placed["state"]
	var cell: Dictionary = after["cells"][open]
	expect(int(cell["kind"]) == Rules.REED and int(cell["age"]) == 1, "placed tile is one turn old")
	expect(int(after["turn"]) == int(board["turn"]) + 1, "a placement advances one turn")
	expect(not bool(Rules.place(after, open, Rules.POOL)["ok"]), "occupied square refused")
	expect(_snap(Rules.place(after, open, Rules.POOL)["state"]) == _snap(after), "refused place returns the unchanged state")
	expect(not bool(Rules.place(after, -1, Rules.STONE)["ok"]), "negative square refused")
	expect(not bool(Rules.place(after, 36, Rules.STONE)["ok"]), "square past the end refused")
	expect(not bool(Rules.place(after, _first_open(after), 0)["ok"]), "empty kind refused")
	expect(not bool(Rules.place(after, _first_open(after), 4)["ok"]), "void kind refused as a tile")
	var stone_only: Dictionary = Rules.board_from_layout(layout, 5)
	expect(not bool(Rules.place(stone_only, _first_open(stone_only), Rules.STONE)["ok"]), "a tile kind not in the garden is refused")

	# Ageing: dust at the garden's dust age, and dust does not age further
	var single: Dictionary = _blank()
	_set_cell(single, 0, Rules.STONE, 1)
	var aged: Dictionary = Rules.age_step(single, 5)
	var aged_cell: Dictionary = aged["state"]["cells"][0]
	expect(bool(aged_cell["dust"]) and int(aged_cell["age"]) == 6, "a tile turns to dust at age six")
	var again: Dictionary = Rules.age_step(aged["state"], 3)
	expect(int(again["state"]["cells"][0]["age"]) == 6, "dust does not age further")
	expect(Rules.age_step(single, 0)["ok"] and _snap(Rules.age_step(single, 0)["state"]) == _snap(single), "zero ageing steps change nothing")
	expect(not bool(Rules.age_step(single, -1)["ok"]), "negative ageing refused")
	expect(not bool(Rules.age_step(single, Rules.MAX_AGE_STEPS + 1)["ok"]), "oversized ageing refused")
	var quick: Dictionary = _blank(6, 6, 4, 18)
	_set_cell(quick, 0, Rules.STONE, 0)
	var fast: Dictionary = Rules.age_step(quick, 4)
	expect(bool(fast["state"]["cells"][0]["dust"]), "a fast garden turns a tile to dust at age four")
	expect(Rules.prime_age(quick) == 2 and Rules.prime_age(single) == 3, "prime age is half the dust age")

	# Beauty: adjacency, symmetry, dust penalty and the stage cue
	var pair: Dictionary = _blank()
	_set_cell(pair, 0, Rules.REED, 1)
	_set_cell(pair, 1, Rules.POOL, 1)
	expect(Rules.beauty(pair) == 3 + 4 + 3, "reed beside pool scores points and a complementary bonus")
	var same: Dictionary = _blank()
	_set_cell(same, 0, Rules.STONE, 1)
	_set_cell(same, 1, Rules.STONE, 1)
	expect(Rules.beauty(same) == 2 + 2 + 1, "two stones earn a small matching bonus")
	var apart: Dictionary = _blank()
	_set_cell(apart, 0, Rules.REED, 1)
	_set_cell(apart, 5, Rules.POOL, 1)
	expect(Rules.beauty(apart) == 3 + 4, "unconnected tiles earn no bonus")
	var wrapped: Dictionary = _blank()
	_set_cell(wrapped, 5, Rules.REED, 1)
	_set_cell(wrapped, 6, Rules.POOL, 1)
	expect(Rules.beauty(wrapped) == 3 + 4, "the last column does not join the first column of the next row")
	var dusty: Dictionary = _blank()
	_set_cell(dusty, 0, Rules.STONE, 6)
	expect(Rules.beauty(dusty) == 0, "beauty never drops below zero")
	_set_cell(dusty, 1, Rules.POOL, 1)
	expect(Rules.beauty(dusty) == 4 - Rules.DUST_PENALTY, "dust subtracts from beauty")
	var aging: Dictionary = _blank(6, 6, 4, 18)
	_set_cell(aging, 0, Rules.STONE, 3)
	expect(Rules.stage_of(aging["cells"][0], Rules.prime_age(aging)) == Rules.STAGE_AGING, "past prime shows the aging stage")
	expect(Rules.stage_of(aging["cells"][0], 3) == Rules.STAGE_NEW, "before prime shows the new stage")
	expect(Rules.stage_of(_with_dust(1)["cells"][0], 3) == Rules.STAGE_DUST, "dust shows the dust stage")
	var ordering: bool = true
	for left in range(Rules.POOL + 1):
		for right in range(Rules.POOL + 1):
			if Rules.pair_bonus(left, right) != Rules.pair_bonus(right, left):
				ordering = false
	expect(ordering, "pair bonus is symmetric for all kinds")

	# Lock thresholds and blocked squares
	expect(not Rules.is_locked(_with_dust(17)), "seventeen dust squares do not lock a 6 by 6 garden")
	expect(Rules.is_locked(_with_dust(18)), "eighteen dust squares lock the garden")
	var locked: Dictionary = _with_dust(18)
	expect(not bool(Rules.place(locked, _first_open(locked), Rules.STONE)["ok"]), "locked garden refuses placement")
	expect(not bool(Rules.place(_with_dust(1), 0, Rules.STONE)["ok"]), "dust square refuses placement")

	# Sweep and banking
	expect(not bool(Rules.sweep(_blank())["ok"]), "an empty garden cannot be swept")
	var young: Dictionary = _tiles_board(1)
	young["turn"] = 1
	young["peak"] = Rules.beauty(young)
	expect(Rules.banked_value(young) == 0, "a garden younger than the minimum banks nothing")
	var at_peak: Dictionary = _tiles_board(1)
	at_peak["peak"] = Rules.beauty(at_peak)
	expect(Rules.banked_value(at_peak) == 14, "sweeping at the peak banks full beauty")
	var decayed: Dictionary = _tiles_board(4)
	decayed["peak"] = 14
	expect(Rules.banked_value(decayed) == 5, "sweeping after decay banks beauty squared over peak")
	expect(Rules.banked_value(decayed) < Rules.banked_value(at_peak), "waiting past the peak banks less")
	var locked_board: Dictionary = _with_dust(18)
	for index in range(18, 36):
		_set_cell(locked_board, index, Rules.POOL, 1)
	locked_board["peak"] = Rules.beauty(locked_board)
	var open_value: int = int(floor(float(Rules.beauty(locked_board) * Rules.beauty(locked_board)) / float(Rules.beauty(locked_board))))
	expect(Rules.banked_value(locked_board) == int(floor(float(open_value) / float(Rules.LOCKED_SWEEP_DIVISOR))), "a locked garden banks a tenth")
	var before_sweep: String = _snap(at_peak)
	var swept: Dictionary = Rules.sweep(at_peak)
	expect(bool(swept["ok"]) and int(swept["banked"]) == 14, "sweep reports the banked value")
	expect(_snap(at_peak) == before_sweep, "sweep leaves the input untouched")
	expect(int(swept["state"]["sweeps"]) == 1 and Rules.tile_count(swept["state"]) == 2, "sweep gives a fresh start with two starter tiles")
	var holed_sweep: Dictionary = Rules.sweep(holed)
	var fresh_holed: Dictionary = holed_sweep["state"]
	expect(fresh_holed["cells"][0]["kind"] == Rules.VOID and int(fresh_holed["lock_dust"]) == int(holed["lock_dust"]), "a sweep keeps the garden's shape and lock")

	# Palettes
	expect(Rules.unlocked_palettes(0) == ["Sand"], "a new player has only the first palette")
	expect(Rules.unlocked_palettes(40).has("Moss"), "forty banked unlocks Moss")
	expect(Rules.unlocked_palettes(260).size() == Rules.PALETTE_UNLOCKS.size(), "enough banking unlocks every palette")
	expect(Rules.unlocked_palettes(-1).is_empty(), "negative banking unlocks nothing")

	# Visual helpers and hints
	expect(Rules.fade_towards(0.2, 0.8, 0.0, 2.0) == 0.2, "no time passed means no fade change")
	expect(Rules.fade_towards(0.0, 1.0, 10.0, 2.0) == 1.0, "fade never overshoots")
	expect(Rules.fade_target(_blank()["cells"][0], 3) == 0.0, "an empty square has no fade")
	expect(Rules.hint_level(0) == 0 and Rules.hint_level(1) == 0, "no hint before two failures")
	expect(Rules.hint_level(Rules.HINT_AFTER_FAILURES) == 1, "the first hint appears after two failures")
	expect(Rules.hint_level(Rules.HINT_AFTER_FAILURES + 1) == 2, "a later hint is plainer")

	# Validation and canonical form
	expect(not Rules.valid_board("nope"), "a string is not a board")
	var short: Dictionary = Rules.new_board(3)
	short["cells"].pop_back()
	expect(not Rules.valid_board(short), "a board with missing squares is rejected")
	var bad_kind: Dictionary = Rules.new_board(3)
	bad_kind["cells"][0] = {"kind": 9, "age": 0, "dust": false}
	expect(not Rules.valid_board(bad_kind), "an unknown tile kind is rejected")
	var bad_dust: Dictionary = Rules.new_board(3)
	bad_dust["cells"][0] = {"kind": Rules.STONE, "age": 2, "dust": true}
	expect(not Rules.valid_board(bad_dust), "dust on a young tile is rejected")
	var bad_size: Dictionary = Rules.new_board(3)
	bad_size["w"] = 7
	expect(not Rules.valid_board(bad_size), "a garden wider than six squares is rejected")
	var bad_lock: Dictionary = Rules.new_board(3)
	bad_lock["lock_dust"] = 0
	expect(not Rules.valid_board(bad_lock), "a garden that locks at zero dust is rejected")
	var floats: Dictionary = Rules.new_board(3)
	floats["turn"] = 2.0
	expect(Rules.valid_board(floats) and typeof(Rules.canonical(floats)["turn"]) == TYPE_INT, "whole floats are accepted and made into ints")
	var fractional: Dictionary = Rules.new_board(3)
	fractional["turn"] = 2.5
	expect(not Rules.valid_board(fractional), "fractional turn is rejected")

	# Garden attempts: budget, target, pass and fail
	var run: Dictionary = GardenRun.start(0)
	expect(GardenRun.valid_run(run) and run["status"] == GardenRun.PLAYING, "a new attempt is valid and playing")
	expect(not GardenRun.valid_run({"garden": 0}), "a partial attempt record is rejected")
	var bad_status: Dictionary = run.duplicate(true)
	bad_status["status"] = "won"
	expect(not GardenRun.valid_run(bad_status), "an unknown attempt status is rejected")
	var first: Dictionary = GardenRun.place(run, _first_open(run["board"]), Rules.STONE)
	expect(bool(first["ok"]) and int(first["run"]["placed"]) == 1, "an attempt counts its placements")
	expect(int(run["placed"]) == 0, "an attempt is not changed by placing")
	var easy: Dictionary = GardenRun.start(0)
	easy["target"] = 1
	var step: Dictionary = easy
	for turn in range(3):
		step = GardenRun.place(step, _first_open(step["board"]), _kind_for(turn))["run"]
	var passing: Dictionary = GardenRun.sweep(step)
	expect(bool(passing["ok"]) and int(passing["banked"]) > 0, "a sweep banks points during an attempt")
	expect(passing["run"]["status"] == GardenRun.PASSED, "reaching the target by sweeping passes the garden")
	expect(not bool(GardenRun.place(passing["run"], 0, Rules.STONE)["ok"]), "a finished attempt refuses placement")
	expect(not bool(GardenRun.sweep(passing["run"])["ok"]), "a finished attempt refuses a sweep")
	var tight: Dictionary = GardenRun.start(0)
	tight["budget"] = 2
	tight["target"] = 100000
	var spent: Dictionary = GardenRun.place(tight, _first_open(tight["board"]), Rules.STONE)["run"]
	var last: Dictionary = GardenRun.place(spent, _first_open(spent["board"]), Rules.REED)
	expect(last["run"]["status"] == GardenRun.FAILED, "using the last placement without reaching the target fails the garden")
	expect(int(last["banked"]) == int(last["run"]["run_banked"]), "the garden is banked when placements run out")
	expect(GardenRun.points_left(last["run"]) > 0, "a failed attempt reports the points still needed")
	var wrong_garden: Dictionary = GardenRun.start(0)
	wrong_garden["garden"] = 99
	expect(not GardenRun.valid_run(wrong_garden), "an attempt for a garden that does not exist is rejected")
	expect(Gardens.count() >= 50, "the catalogue holds at least fifty gardens")

	# Undo: one step back to the run before the last placement
	var undo_base: Dictionary = GardenRun.start(0)
	var undo_cell: int = _first_open(undo_base["board"])
	var undo_moved: Dictionary = GardenRun.place(undo_base, undo_cell, Rules.STONE)
	expect(bool(undo_moved["ok"]) and GardenRun.can_undo(undo_moved["run"]), "a placement can be taken back")
	expect(GardenRun.valid_run(undo_moved["run"]), "a run holding an undo step is still valid")
	var undo_back: Dictionary = GardenRun.undo(undo_moved["run"])
	expect(bool(undo_back["ok"]) and _without_last(undo_back["run"]) == _without_last(undo_base), "undo after one placement restores the run before it")
	expect(not undo_back["run"].has("last") and not GardenRun.can_undo(undo_back["run"]), "undo leaves no further step")
	var refused_fresh: Dictionary = GardenRun.undo(undo_base)
	expect(not bool(refused_fresh["ok"]) and String(refused_fresh["reason"]) == "There is no placement to take back.", "undo is refused with nothing to take back")
	expect(_snap(refused_fresh["run"]) == _snap(undo_base), "a refused undo returns the run unchanged")
	expect(not bool(GardenRun.undo(undo_back["run"])["ok"]), "a second undo in a row is refused")
	var undo_snap: String = _snap(undo_moved["run"])
	GardenRun.undo(undo_moved["run"])
	expect(_snap(undo_moved["run"]) == undo_snap, "undo does not change the run it was given")
	var refused_occupied: Dictionary = GardenRun.place(undo_moved["run"], undo_cell, Rules.REED)
	expect(not bool(refused_occupied["ok"]) and GardenRun.can_undo(refused_occupied["run"]), "a refused placement keeps the undo step")
	var undo_second: Dictionary = GardenRun.place(undo_moved["run"], _first_open(undo_moved["run"]["board"]), Rules.REED)
	expect(bool(undo_second["ok"]) and int(undo_second["run"]["placed"]) == 2 and int(undo_second["run"]["last"]["placed"]) == 1, "a second placement replaces the undo step with the newer one")
	var undo_swept: Dictionary = GardenRun.sweep(undo_moved["run"])
	expect(bool(undo_swept["ok"]) and not undo_swept["run"].has("last") and not GardenRun.can_undo(undo_swept["run"]), "a sweep clears the undo step")
	expect(not bool(GardenRun.undo(undo_swept["run"])["ok"]), "undo is refused after a sweep")
	var budget_two: Dictionary = GardenRun.start(0)
	budget_two["budget"] = 2
	var budget_first: Dictionary = GardenRun.place(budget_two, _first_open(budget_two["board"]), Rules.STONE)["run"]
	var budget_end: Dictionary = GardenRun.place(budget_first, _first_open(budget_first["board"]), Rules.REED)["run"]
	expect(GardenRun.can_undo(budget_first) and not budget_end.has("last") and not GardenRun.can_undo(budget_end), "the placement that uses the last square clears the undo step")
	var one_square: Dictionary = GardenRun.start(0)
	one_square["budget"] = 1
	var used_up: Dictionary = GardenRun.place(one_square, _first_open(one_square["board"]), Rules.STONE)
	expect(bool(used_up["ok"]) and String(used_up["run"]["status"]) != GardenRun.PLAYING, "a one-placement budget ends the attempt on its first placement")
	expect(not used_up["run"].has("last") and not bool(GardenRun.undo(used_up["run"])["ok"]), "undo is refused after the placement that ended the attempt")
	var undo_input: String = _snap(undo_moved["run"])
	GardenRun.undo(undo_moved["run"])
	expect(_snap(undo_moved["run"]) == undo_input, "undo leaves its input exactly as it was")

	# 1,000 seeded place-and-undo pairs over gardens 0, 15, 35 and 55
	var walk_rng := RandomNumberGenerator.new()
	walk_rng.seed = 20261201
	var walk_gardens: Array = [0, 15, 35, 55]
	var pairs: int = 0
	var mismatches: int = 0
	var tries: int = 0
	var walk: Dictionary = GardenRun.start(0)
	while pairs < 1000 and tries < 50000:
		tries += 1
		var state: Dictionary = walk["board"]
		var free_squares: Array = []
		for index in range(state["cells"].size()):
			var square: Dictionary = state["cells"][index]
			if int(square["kind"]) == Rules.EMPTY and not bool(square["dust"]):
				free_squares.append(index)
		if String(walk["status"]) != GardenRun.PLAYING or free_squares.is_empty() or Rules.is_locked(state):
			walk = GardenRun.start(int(walk_gardens[walk_rng.randi_range(0, walk_gardens.size() - 1)]))
			continue
		var pick_cell: int = int(free_squares[walk_rng.randi_range(0, free_squares.size() - 1)])
		var allowed: Array = state["kinds"]
		var pick_kind: int = int(allowed[walk_rng.randi_range(0, allowed.size() - 1)])
		var before_run: Dictionary = walk
		var pair_step: Dictionary = GardenRun.place(walk, pick_cell, pick_kind)
		if not bool(pair_step["ok"]):
			mismatches += 1
			break
		if GardenRun.can_undo(pair_step["run"]):
			var rewound: Dictionary = GardenRun.undo(pair_step["run"])
			if not bool(rewound["ok"]) or _without_last(rewound["run"]) != _without_last(before_run):
				mismatches += 1
			walk = GardenRun.place(rewound["run"], pick_cell, pick_kind)["run"]
		else:
			walk = pair_step["run"]
		pairs += 1
	expect(pairs == 1000 and mismatches == 0, "1,000 seeded place and undo pairs restore the run exactly (%d pairs, %d mismatches)" % [pairs, mismatches])

	print("Dust & Gold rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
