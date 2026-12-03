extends SceneTree
## Kalah rules (DESIGN.md §Rules): hand-worked sowing cases, stone conservation,
## the end-of-game sweep, and a seeded Ines vs Tomas simulation.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const GAMES := 300
const MOVE_LIMIT := 300
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _zeros() -> Array:
	var b: Array = []
	for i in range(14):
		b.append(0)
	return b


func _with(pairs: Dictionary) -> Array:
	var b := _zeros()
	for k in pairs:
		b[int(k)] = int(pairs[k])
	return b


func _run() -> void:
	_test_start_and_legal()
	_test_wrap_skips_opponent_store()
	_test_opponent_wrap_skips_store_six()
	_test_extra_turn()
	_test_capture_from_empty_pit()
	_test_no_capture_when_opposite_empty()
	_test_no_capture_on_opponent_side()
	_test_landing_and_illegal_picks()
	_test_game_over_and_sweep()
	_test_winner_and_valid_board()
	_test_sow_never_mutates_input()
	_run_simulation()
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_start_and_legal() -> void:
	var s4 := R.start(4)
	expect(s4 == [4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0], "start(4) lays out 4 per pit, empty stores")
	expect(R.total_stones(R.start(3)) == 36, "quick game starts with 36 stones")
	expect(R.total_stones(s4) == 48, "classic game starts with 48 stones")
	expect(R.legal(s4, 0) == [0, 1, 2, 3, 4, 5], "side 0 may lift any of its six pits")
	expect(R.legal(_with({2: 2, 5: 1, 9: 3}), 0) == [2, 5], "legal lists only side 0's non-empty pits")
	expect(R.legal(_with({2: 2, 5: 1, 9: 3}), 1) == [9], "legal lists only side 1's non-empty pits")


## Side 0 lifts 9 from pit 5: stores 6, 7-12, then wraps to 0 and 1 (13 skipped).
## The last stone lands alone in pit 1 opposite a stone in pit 11, so it captures 2.
func _test_wrap_skips_opponent_store() -> void:
	var b := _with({5: 9})
	var r: Dictionary = R.sow(b, 0, 5)
	expect(r["path"] == [6, 7, 8, 9, 10, 11, 12, 0, 1], "wrap path skips opponent store 13")
	expect(r["last"] == 1 and not bool(r["extra_turn"]), "wrap ends in pit 1 without an extra turn")
	expect(int(r["captured"]) == 2, "wrap capture takes the stone and the one opposite")
	expect(r["board"] == [1, 0, 0, 0, 0, 0, 3, 1, 1, 1, 1, 0, 1, 0], "wrap board after capture")
	expect(R.total_stones(r["board"]) == 9, "wrap conserves the 9 stones")


## Side 1 lifts 9 from pit 12: stores 13, then 0-5, skipping store 6, then 7-8.
## Its last stone lands alone in pit 8 opposite pit 4 (1 stone): capture of 2.
func _test_opponent_wrap_skips_store_six() -> void:
	var b := _with({12: 9})
	var r: Dictionary = R.sow(b, 1, 12)
	expect(r["path"] == [13, 0, 1, 2, 3, 4, 5, 7, 8], "side 1 wrap skips store 6")
	expect(int(r["captured"]) == 2 and r["last"] == 8, "side 1 captures opposite pit 4")
	expect(r["board"] == [1, 1, 1, 1, 0, 1, 0, 1, 0, 0, 0, 0, 0, 3], "side 1 board after wrap and capture")


func _test_extra_turn() -> void:
	var r: Dictionary = R.sow(_with({4: 2}), 0, 4)
	expect(bool(r["extra_turn"]) and int(r["captured"]) == 0, "last stone in own store gives an extra turn")
	expect(r["board"] == [0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0], "extra-turn board")
	var r1: Dictionary = R.sow(_with({11: 2}), 1, 11)
	expect(bool(r1["extra_turn"]) and r1["last"] == 13, "side 1 extra turn lands in store 13")


func _test_capture_from_empty_pit() -> void:
	var r: Dictionary = R.sow(_with({4: 1, 7: 5}), 0, 4)
	expect(int(r["captured"]) == 6 and not bool(r["extra_turn"]), "stone in empty pit takes opposite stones")
	expect(r["board"] == [0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0], "capture moves both stones to store 6")


func _test_no_capture_when_opposite_empty() -> void:
	var r: Dictionary = R.sow(_with({4: 1, 9: 3}), 0, 4)
	expect(int(r["captured"]) == 0, "no capture when the opposite pit is empty")
	expect(r["board"] == [0, 0, 0, 0, 0, 1, 0, 0, 0, 3, 0, 0, 0, 0], "stone stays in its pit when nothing is captured")


func _test_no_capture_on_opponent_side() -> void:
	var r: Dictionary = R.sow(_with({4: 2, 5: 3}), 0, 5)
	expect(int(r["captured"]) == 0 and r["last"] == 8, "landing in an empty opponent pit captures nothing")
	expect(r["board"] == [0, 0, 0, 0, 2, 0, 1, 1, 1, 0, 0, 0, 0, 0], "opponent-side landing board")


func _test_landing_and_illegal_picks() -> void:
	var b := _with({5: 9})
	expect(R.landing(b, 0, 5) == 1, "landing reports the final pit")
	expect(R.landing(b, 0, 2) == -1, "landing is -1 for an empty pit")
	expect(R.landing(b, 1, 5) == -1, "landing is -1 for the other side's pit")
	var bad: Dictionary = R.sow(b, 0, 9)
	expect(bad["board"] == b and bad["last"] == -1 and bad["path"].is_empty(), "illegal pick leaves the board unchanged")


func _test_game_over_and_sweep() -> void:
	var over := _with({6: 10, 7: 2, 13: 7})
	expect(R.game_over(over), "game over when side 0's pits are empty")
	expect(not R.game_over(_with({0: 1, 7: 1})), "game continues while both sides have stones")
	var swept: Array = R.finish(over)
	expect(swept == [0, 0, 0, 0, 0, 0, 10, 0, 0, 0, 0, 0, 0, 9], "sweep moves remaining stones to their owners' stores")
	expect(R.total_stones(swept) == 19, "sweep conserves stones")
	var capture_end: Dictionary = R.sow(_with({4: 1, 7: 5}), 0, 4)
	expect(R.game_over(capture_end["board"]), "a capture that empties side 1 ends the game")
	expect(R.finish(capture_end["board"])[6] == 6, "the end sweep adds nothing when side 0 is empty")


func _test_winner_and_valid_board() -> void:
	expect(R.winner(_with({6: 29, 13: 19})) == 0, "more stones in store 6 wins for side 0")
	expect(R.winner(_with({6: 19, 13: 29})) == 1, "more stones in store 13 wins for side 1")
	expect(R.winner(_with({6: 24, 13: 24})) == -1, "equal stores are a draw")
	expect(R.valid_board(R.start(4), 4), "a fresh classic board is valid")
	expect(not R.valid_board(R.start(4), 3), "a board with the wrong stone total is invalid")
	expect(not R.valid_board([1, 2, 3], 4), "a short array is invalid")
	var neg := R.start(4)
	neg[0] = -1
	expect(not R.valid_board(neg, 4), "a negative pit is invalid")


func _test_sow_never_mutates_input() -> void:
	var b := _with({5: 9})
	var snapshot := b.duplicate()
	R.sow(b, 0, 5)
	R.finish(b)
	expect(b == snapshot, "sow and finish never mutate their input")


## 300 seeded games, Ines vs Tomas, alternating who moves first. Every game must end
## within MOVE_LIMIT moves, conserve stones after every move, and play only legal() moves.
func _run_simulation() -> void:
	var started := Time.get_ticks_msec()
	var ended := 0
	var longest := 0
	var stone_errors := 0
	var illegal := 0
	var game_wins := [0, 0, 0]
	for k in range(GAMES):
		var result := _play_game(k)
		if bool(result["ended"]):
			ended += 1
		longest = maxi(longest, int(result["moves"]))
		stone_errors += int(result["stone_errors"])
		illegal += int(result["illegal"])
		game_wins[int(result["winner"]) + 1] += 1
	expect(ended == GAMES, "all %d simulated games end within %d moves (ended %d, longest %d)" % [GAMES, MOVE_LIMIT, ended, longest])
	expect(stone_errors == 0, "every simulated move conserves stones (errors %d)" % stone_errors)
	expect(illegal == 0, "every simulated move is in legal() (illegal %d)" % illegal)
	print("simulation games=%d ended=%d longest=%d ines_wins=%d tomas_wins=%d draws=%d ms=%d" % [GAMES, ended, longest, game_wins[1], game_wins[2], game_wins[0], Time.get_ticks_msec() - started])


func _play_game(k: int) -> Dictionary:
	var board := R.start(4)
	var total := R.total_stones(board)
	var ines_side := k % 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + k
	var side := 0
	var moves := 0
	var stone_errors := 0
	var illegal := 0
	while not R.game_over(board) and moves < MOVE_LIMIT:
		var level := 0 if side == ines_side else 1
		var pick: int = int(AI.choose(board, side, level, rng, false)["pit"])
		if not R.legal(board, side).has(pick):
			illegal += 1
			break
		var r: Dictionary = R.sow(board, side, pick)
		board = r["board"]
		if R.total_stones(board) != total:
			stone_errors += 1
		moves += 1
		if not bool(r["extra_turn"]):
			side = 1 - side
	var ended := R.game_over(board)
	if ended:
		board = R.finish(board)
	if R.total_stones(board) != total:
		stone_errors += 1
	var winner := R.winner(board) if ended else -1
	var seat_winner := -1
	if winner >= 0:
		seat_winner = 0 if winner == ines_side else 1
	return {"ended": ended, "moves": moves, "stone_errors": stone_errors, "illegal": illegal, "winner": seat_winner}
