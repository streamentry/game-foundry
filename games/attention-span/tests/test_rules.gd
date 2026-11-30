extends SceneTree
## Headless rule checks for Attention Span (GF-109). Run with:
##   godot --headless --path games/attention-span --script res://tests/test_rules.gd
const Rules = preload("res://scripts/rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func board_from(cells: Dictionary) -> Array:
	var b: Array = []
	for i in 16:
		b.append(null)
	for k in cells.keys():
		b[int(k)] = cells[k]
	return b


func tile(tier: int, timer: int = -1) -> Dictionary:
	var value: int = timer
	if value < 0:
		value = 4 if tier <= 3 else 0
	return {"kind": "tile", "tier": tier, "timer": value}


func doom() -> Dictionary:
	return {"kind": "doom", "tier": 0, "timer": 0}


func state_of(board: Array, pace: String = "standard", rng: int = 12345) -> Dictionary:
	return {"rng": rng, "pace": pace, "board": board, "score": 0, "moves": 0,
		"over": not Rules.has_move(board, pace)}


func json(v: Variant) -> String:
	return JSON.stringify(v)


func _initialize() -> void:
	_test_new_game()
	_test_timer_on_changing_moves_only()
	_test_rot_into_doomscroll()
	_test_doomscroll_is_wall()
	_test_clear_on_focus_creation()
	_test_aura_pauses_countdown()
	_test_new_tiles_not_decremented()
	_test_merge_once_and_timers()
	_test_thread_has_no_timer()
	_test_cap_eight()
	_test_no_change_move_spawns_nothing()
	_test_game_over()
	_test_immutability()
	_test_determinism()
	_test_spawn_odds()
	_test_gentle_vs_standard()
	_test_validation()
	_test_daily_seed()
	_test_newly_paused()
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_new_game() -> void:
	var s: Dictionary = Rules.new_game(42, {"pace": "standard"})
	expect(s["board"].size() == 16, "board has 16 cells")
	var tiles: int = 0
	for c in s["board"]:
		if c != null:
			tiles += 1
			expect(int(c["timer"]) == 4 and int(c["tier"]) <= 2, "opening noise tiles start with a full standard countdown")
	expect(tiles == 2, "a new run opens with exactly two tiles")
	expect(int(s["score"]) == 0 and int(s["moves"]) == 0 and not bool(s["over"]), "fresh run has zero score, zero moves, not over")
	expect(Rules.valid_state(s), "new game is a valid state")
	var bad: Dictionary = Rules.new_game(42, {"pace": "nonsense"})
	expect(str(bad["pace"]) == "gentle", "unknown pace falls back to the Gentle default")
	expect(str(Rules.new_game(7)["pace"]) == "gentle", "a new game with no options uses Gentle")
	expect(Rules.countdown("nonsense") == 6, "unknown pace countdown uses the Gentle default")
	expect(Rules.new_game(0)["rng"] != 0, "zero seed still gives a non-zero PRNG word")


func _test_timer_on_changing_moves_only() -> void:
	# Clip at the left edge: a left swipe changes nothing, so the countdown must not move.
	var board: Array = board_from({0: tile(1, 2)})
	var s: Dictionary = state_of(board)
	var before: String = json(s)
	var r: Dictionary = Rules.apply_move(s, "left")
	expect(not bool(r["changed"]), "left swipe with tile already at edge is not a change")
	expect(json(r["state"]) == before, "non-changing move returns an identical state")
	expect(int(r["state"]["rng"]) == 12345, "non-changing move leaves the PRNG untouched")
	# Same tile, but a second tile forces a real change: the countdown ticks once.
	var board2: Array = board_from({0: tile(1, 2), 15: tile(1, 3)})
	var r2: Dictionary = Rules.apply_move(state_of(board2), "left")
	expect(bool(r2["changed"]), "left swipe that moves the far tile is a change")
	expect(int(r2["state"]["board"][0]["timer"]) == 1, "changing move takes exactly one off the countdown")
	expect(int(r2["state"]["moves"]) == 1, "changing move counts one move")


func _test_rot_into_doomscroll() -> void:
	var board: Array = board_from({1: tile(1, 1)})
	var r: Dictionary = Rules.apply_move(state_of(board), "left")
	expect(bool(r["changed"]), "rot scenario moves the clip")
	var b: Array = r["state"]["board"]
	expect(str(b[0]["kind"]) == "doom" and int(b[0]["tier"]) == 0, "a clip reaching zero rots into Doomscroll")
	expect(b[1] == null or str(b[1]["kind"]) == "tile", "no leftover rotted tile at the old cell")
	var board2: Array = board_from({0: doom(), 3: tile(1, 4)})
	var r2: Dictionary = Rules.apply_move(state_of(board2), "left")
	expect(str(r2["state"]["board"][0]["kind"]) == "doom", "existing Doomscroll stays Doomscroll")


func _test_doomscroll_is_wall() -> void:
	var board: Array = board_from({1: doom(), 3: tile(1, 4)})
	var r: Dictionary = Rules.apply_move(state_of(board), "left")
	var b: Array = r["state"]["board"]
	expect(str(b[1]["kind"]) == "doom", "Doomscroll never moves")
	expect(b[2] != null and str(b[2]["kind"]) == "tile", "a tile stops against Doomscroll")
	expect(b[3] == null, "the tile leaves its old cell")
	var board2: Array = board_from({1: doom(), 0: tile(1, 4)})
	var r2: Dictionary = Rules.apply_move(state_of(board2), "right")
	expect(not bool(r2["changed"]), "a tile cannot slide through Doomscroll, so the move does nothing")
	var board3: Array = board_from({0: tile(1, 4), 1: tile(1, 4), 2: doom()})
	var r3: Dictionary = Rules.apply_move(state_of(board3), "left")
	expect(int(r3["state"]["board"][0]["tier"]) == 2, "two clips merge on the near side of Doomscroll")


func _test_clear_on_focus_creation() -> void:
	# Two Threads merge into an Essay at index 4, next to doom at index 0.
	var board: Array = board_from({4: tile(4), 5: tile(4), 0: doom()})
	var r: Dictionary = Rules.apply_move(state_of(board), "left")
	var s: Dictionary = r["state"]
	expect(bool(r["changed"]), "two Threads merging is a change")
	expect(str(s["board"][4]["kind"]) == "tile" and int(s["board"][4]["tier"]) == 5, "Thread + Thread creates an Essay")
	expect(s["board"][0] == null, "new focus tile clears the Doomscroll beside it")
	expect(int(s["score"]) == 32 + 25, "score is merge value 32 plus 25 for the cleared doom")
	# Doomscroll not adjacent to the new focus tile must survive.
	var board2: Array = board_from({4: tile(4), 5: tile(4), 11: doom()})
	var s2: Dictionary = Rules.apply_move(state_of(board2), "left")["state"]
	expect(str(s2["board"][11]["kind"]) == "doom", "Doomscroll away from a new focus tile stays")


func _test_aura_pauses_countdown() -> void:
	# Essay at 5 after the slide has a Clip beside it at 4: that Clip is paused.
	var board: Array = board_from({5: tile(5), 6: tile(1, 3), 15: tile(1, 3)})
	var r: Dictionary = Rules.apply_move(state_of(board), "left")
	var b: Array = r["state"]["board"]
	expect(bool(r["changed"]), "aura scenario is a changing move")
	expect(str(b[4]["kind"]) == "tile" and int(b[4]["tier"]) == 5, "Essay slid to index 4")
	expect(Rules.aura_cells(b) == [5], "clip at index 5 is paused by the Essay")
	expect(int(b[5]["timer"]) == 3, "paused clip keeps its countdown")
	expect(int(b[12]["timer"]) == 2, "unpaused clip on the far row still counts down")
	expect(Rules.is_focus(b[4]) and not Rules.is_focus(b[5]), "focus test is tier >= 5 only")


func _test_new_tiles_not_decremented() -> void:
	# Two Memes merge into a Hot Take in the move they are created: full countdown kept.
	var board: Array = board_from({0: tile(2), 1: tile(2)})
	var s: Dictionary = Rules.apply_move(state_of(board), "left")["state"]
	expect(int(s["board"][0]["tier"]) == 3, "two Memes merge into a Hot Take")
	expect(int(s["board"][0]["timer"]) == 4, "a tile created this move keeps its full countdown")
	# Spawned tiles also start full: after any changing move, every noise tile is at most 4 and
	# the tiles that were never touched by the move drop by one.
	var board2: Array = board_from({0: tile(1, 4), 15: tile(1, 4)})
	var s2: Dictionary = Rules.apply_move(state_of(board2), "up")["state"]
	var fresh_ok: bool = true
	for c in s2["board"]:
		if c != null and int(c["timer"]) > 4:
			fresh_ok = false
	expect(fresh_ok, "no countdown exceeds its maximum after a move")


func _test_merge_once_and_timers() -> void:
	var board: Array = board_from({0: tile(2), 1: tile(2), 2: tile(2)})
	var s: Dictionary = Rules.apply_move(state_of(board), "left")["state"]
	expect(int(s["board"][0]["tier"]) == 3, "first pair merges")
	expect(int(s["board"][1]["tier"]) == 2, "third Meme cannot merge again in the same move")
	expect(int(s["score"]) == 8, "merge scores the new tile's value 2^3")
	var clips: Dictionary = {0: tile(1), 1: tile(1)}
	var s2: Dictionary = Rules.apply_move(state_of(board_from(clips)), "left")["state"]
	expect(int(s2["board"][0]["tier"]) == 2 and int(s2["board"][0]["timer"]) == 4, "two Clips merge to a Meme with a full countdown")


func _test_thread_has_no_timer() -> void:
	var board: Array = board_from({8: tile(3), 9: tile(3)})
	var s: Dictionary = Rules.apply_move(state_of(board), "left")["state"]
	expect(int(s["board"][8]["tier"]) == 4, "two Hot Takes make a Thread")
	expect(int(s["board"][8]["timer"]) == 0, "a Thread has no countdown")
	expect(Rules.valid_state(s), "state with a Thread is valid")


func _test_cap_eight() -> void:
	var board: Array = board_from({0: tile(8), 1: tile(8)})
	var r: Dictionary = Rules.apply_move(state_of(board), "left")
	expect(not bool(r["changed"]), "two Deep Focus tiles do not merge past the cap")
	var board2: Array = board_from({0: tile(7), 1: tile(7)})
	var s2: Dictionary = Rules.apply_move(state_of(board2), "left")["state"]
	expect(int(s2["board"][0]["tier"]) == 8, "two Long Reads merge into a Deep Focus")


func _test_no_change_move_spawns_nothing() -> void:
	var board: Array = board_from({0: tile(1, 4), 1: tile(2, 4)})
	var s: Dictionary = state_of(board)
	var r: Dictionary = Rules.apply_move(s, "left")
	expect(not bool(r["changed"]), "packed row against the wall is no change")
	expect(json(r["state"]) == json(s), "no spawn and no PRNG advance on a no-change move")
	expect(not bool(Rules.apply_move(s, "sideways")["changed"]), "unknown direction is a no-change move")


func _test_game_over() -> void:
	var board: Array = []
	for i in 16:
		var r: int = i / 4
		var c: int = i % 4
		board.append(tile(1 if (r + c) % 2 == 0 else 2, 4))
	var s: Dictionary = state_of(board)
	expect(bool(s["over"]), "full checkerboard with no equal neighbours is game over")
	for dir in ["left", "right", "up", "down"]:
		expect(not bool(Rules.apply_move(s, dir)["changed"]), "game over: %s changes nothing" % dir)
	expect(Rules.valid_state(s), "over state validates")
	var open: Array = board_from({0: tile(1, 4)})
	expect(not bool(state_of(open)["over"]), "a board with room is not over")
	var wrong: Dictionary = state_of(open)
	wrong["over"] = true
	expect(not Rules.valid_state(wrong), "a state claiming game over while moves exist is invalid")


func _test_immutability() -> void:
	var s: Dictionary = Rules.new_game(7)
	var before: String = json(s)
	var r: Dictionary = Rules.apply_move(s, "left")
	expect(json(s) == before, "apply_move leaves its input untouched")
	expect(json(r["state"]) != before or not bool(r["changed"]), "a changing move gives a new state")
	var board: Array = board_from({0: tile(1, 4), 1: tile(1, 4)})
	var inp: Dictionary = state_of(board)
	var before2: String = json(inp)
	Rules.apply_move(inp, "left")
	expect(json(inp) == before2, "input with tiles is not mutated by a merge")


func _test_determinism() -> void:
	var moves: Array = ["left", "up", "right", "down", "left", "left", "up", "right", "down", "up"]
	var a: Dictionary = Rules.new_game(2026)
	var b: Dictionary = Rules.new_game(2026)
	expect(json(a) == json(b), "same seed gives the same opening board")
	for m in moves:
		a = Rules.apply_move(a, m)["state"]
		b = Rules.apply_move(b, m)["state"]
	expect(json(a) == json(b), "same seed and same moves give the same game")
	var c: Dictionary = Rules.new_game(2027)
	expect(json(c) != json(Rules.new_game(2026)), "different seeds give different openings")


func _test_spawn_odds() -> void:
	var clips: int = 0
	var total: int = 0
	for seed_value in range(1, 1001):
		var s: Dictionary = Rules.new_game(seed_value * 7919)
		for c in s["board"]:
			if c != null:
				total += 1
				if int(c["tier"]) == 1:
					clips += 1
	var share: float = float(clips) / float(total)
	expect(total == 2000, "opening spawns total 2000 across 1000 seeds")
	expect(share > 0.85 and share < 0.95, "Clip share near 90 percent, got %.3f" % share)


func _test_gentle_vs_standard() -> void:
	var gentle_ok: bool = true
	var standard_ok: bool = true
	for seed_value in range(1, 50):
		for c in Rules.new_game(seed_value, {"pace": "gentle"})["board"]:
			if c != null and int(c["timer"]) != 6:
				gentle_ok = false
		for c in Rules.new_game(seed_value, {"pace": "standard"})["board"]:
			if c != null and int(c["timer"]) != 4:
				standard_ok = false
	expect(gentle_ok, "gentle noise starts with 6 moves")
	expect(standard_ok, "standard noise starts with 4 moves")
	var r: Dictionary = Rules.apply_move(state_of(board_from({1: tile(1, 6)}), "gentle"), "left")
	expect(bool(r["changed"]) and int(r["state"]["board"][0]["timer"]) == 5, "gentle countdown ticks down from 6")


func _test_validation() -> void:
	var s: Dictionary = Rules.new_game(9)
	var broken: Dictionary = s.duplicate(true)
	broken["board"][0] = {"kind": "tile", "tier": 9, "timer": 0}
	expect(not Rules.valid_state(broken), "tier above cap is invalid")
	broken = s.duplicate(true)
	broken["board"][0] = {"kind": "tile", "tier": 1, "timer": 99}
	expect(not Rules.valid_state(broken), "timer above countdown is invalid")
	broken = s.duplicate(true)
	broken["board"][0] = {"kind": "tile", "tier": 5, "timer": 2}
	expect(not Rules.valid_state(broken), "focus tile with a timer is invalid")
	broken = s.duplicate(true)
	broken["rng"] = 0
	expect(not Rules.valid_state(broken), "zero PRNG word is invalid")
	broken = s.duplicate(true)
	broken["pace"] = "hard"
	expect(not Rules.valid_state(broken), "unknown pace is invalid")


func _test_daily_seed() -> void:
	var a: int = Rules.daily_seed(2026, 11, 30)
	expect(a == Rules.daily_seed(2026, 11, 30), "the daily seed is stable for a date")
	expect(a != Rules.daily_seed(2026, 12, 1), "the next day gives a different seed")
	expect(a != Rules.daily_seed(2025, 11, 30), "the same month and day in another year gives a different seed")
	expect(a >= 0 and a <= 0xFFFFFFFF, "the daily seed fits 32 bits")
	var one: String = json(Rules.new_game(a, {"pace": "gentle"}))
	expect(one == json(Rules.new_game(Rules.daily_seed(2026, 11, 30), {"pace": "gentle"})), "the same date gives the same board")
	var days: Dictionary = {}
	for d in range(1, 29):
		days[Rules.daily_seed(2026, 2, d)] = true
	expect(days.size() == 28, "consecutive days in one month give 28 different seeds")


func _test_newly_paused() -> void:
	# Focus at index 5 pauses the noise tiles beside it (1, 4, 6, 9 are neighbours of 5).
	var before: Array = board_from({1: tile(1, 4), 4: tile(2, 4), 6: tile(3, 4), 9: tile(1, 4)})
	var after: Array = before.duplicate()
	after[5] = tile(5)
	var fresh: Array = Rules.newly_paused(before, after)
	fresh.sort()
	expect(fresh == [1, 4, 6, 9], "a new focus tile reports the four noise neighbours it pauses")
	expect(Rules.newly_paused(after, after).is_empty(), "nothing is newly paused when the board is unchanged")
	expect(Rules.newly_paused(after, after).is_empty() and Rules.aura_cells(after).size() == 4, "noise already paused is not reported again")
	var partial: Array = Rules.newly_paused(board_from({}), board_from({1: tile(1, 4), 5: tile(5), 6: tile(3, 4)}))
	partial.sort()
	expect(partial == [1, 6], "a board with only some neighbours reports only the noise it pauses")
