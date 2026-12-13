extends SceneTree
## Pure Four in a Row rules and the computer: gravity, every kind of four, the draw,
## saved-game validation, undo by replay, the three levels and whole games.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const DRAW_MOVES := [6, 3, 5, 2, 2, 5, 5, 2, 6, 3, 6, 2, 4, 6, 3, 0, 5, 5, 3, 4, 6, 6, 2, 5, 2, 4, 0, 4, 1, 3, 1, 0, 4, 1, 1, 1, 0, 1, 0, 3, 4, 0]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func play(number: int, cols: Array) -> Dictionary:
	var st := R.new_game(number)
	for c in cols:
		st = R.drop(st, c)
	return st


func _initialize() -> void:
	_basics()
	_gravity()
	_fours()
	_draw()
	_persistence()
	_bitboards()
	_ai_tactics()
	_ai_levels()
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _basics() -> void:
	var a := R.new_game(1)
	expect((a["grid"] as Array).size() == 42 and a["turn"] == 1 and a["first"] == 1, "game 1 is an empty 7x6 grid and player 1 opens")
	expect(R.new_game(2)["turn"] == 2 and R.new_game(3)["turn"] == 1, "the opener alternates with the game number")
	expect(R.new_game(8)["grid"] == R.new_game(8)["grid"] and R.legal_cols(a).size() == 7, "a number always gives the same game; all seven columns are open")
	var b := R.drop(a, 3)
	expect(a["moves"].is_empty() and (a["grid"] as Array).count(0) == 42, "dropping never mutates the old state")
	expect(b["turn"] == 2 and b["moves"] == [3], "turns alternate after a drop")


func _gravity() -> void:
	var st := R.new_game(1)
	st = R.drop(st, 3)
	expect(st["grid"][5 * 7 + 3] == 1, "a disc falls to the bottom row")
	st = R.drop(st, 3)
	expect(st["grid"][4 * 7 + 3] == 2, "the next disc stacks on top")
	expect(R.landing_row(st["grid"], 3) == 3 and R.landing_row(st["grid"], 0) == 5, "landing_row follows the stack")
	for i in 4:
		st = R.drop(st, 3)
	expect(not R.can_drop(st, 3) and R.landing_row(st["grid"], 3) == -1, "a full column refuses more discs")
	var same := R.drop(st, 3)
	expect(same["moves"] == st["moves"] and same["turn"] == st["turn"], "a drop in a full column changes nothing")
	expect(not R.can_drop(st, -1) and not R.can_drop(st, 7), "columns outside 0..6 are refused")
	expect(R.legal_cols(st).size() == 6 and not (3 in R.legal_cols(st)), "legal columns skip the full one")


func _line_ok(st: Dictionary, who: int) -> bool:
	var line: Array = st["line"]
	if line.size() < 4:
		return false
	for cell in line:
		if st["grid"][cell[0] * 7 + cell[1]] != who:
			return false
	return true


func _fours() -> void:
	# Player 1 opens in game 1. Player 2 plays filler on the far columns.
	var h := play(1, [0, 0, 1, 1, 2, 2, 3])
	expect(h["over"] and h["winner"] == 1 and _line_ok(h, 1), "four across wins")
	var v := play(1, [3, 4, 3, 4, 3, 4, 3])
	expect(v["over"] and v["winner"] == 1 and _line_ok(v, 1) and v["line"].size() == 4, "four up and down wins")
	# Rising diagonal for player 1: cells (bottom) c0 r0, c1 r1, c2 r2, c3 r3.
	var d1 := play(1, [0, 1, 1, 2, 3, 2, 2, 3, 6, 3, 3])
	expect(d1["over"] and d1["winner"] == 1 and _line_ok(d1, 1), "four on a rising diagonal wins")
	# Falling diagonal: mirror of the above.
	var d2 := play(1, [6, 5, 5, 4, 3, 4, 4, 3, 0, 3, 3])
	expect(d2["over"] and d2["winner"] == 1 and _line_ok(d2, 1), "four on a falling diagonal wins")
	var two := play(2, [0, 6, 1, 6, 2, 6, 3, 6])
	expect(two["winner"] == 2 or two["over"], "a game starting with player 2 also ends on four")
	var before := play(1, [0, 0, 1, 1, 2, 2])
	expect(not before["over"] and before["winner"] == 0, "three in a row is not a win")
	var after := R.drop(h, 4)
	expect(after["moves"] == h["moves"], "no discs after the game is over")
	expect(R.winning_cols(before, 1) == [3], "winning_cols names the column that wins now")
	expect(R.winning_cols(before, 2).is_empty(), "a win in the air (no disc under it yet) does not count")
	var five := R.new_game(1)
	for c in [0, 6, 1, 6, 3, 6, 4, 5, 2]:
		five = R.drop(five, c)
	expect(five["over"] and five["winner"] == 1 and five["line"].size() == 5, "a run of five is reported in full")


func _draw() -> void:
	var st := play(1, DRAW_MOVES)
	expect(st["over"] and st["draw"] and st["winner"] == 0 and (st["moves"] as Array).size() == 42, "a full grid with no four is a draw")
	expect(R.legal_cols(st).is_empty(), "no moves are left after a draw")
	var almost := play(1, DRAW_MOVES.slice(0, 41))
	expect(not almost["over"], "one move short of full is not yet over")


func _persistence() -> void:
	var st := play(5, [3, 3, 2, 4])
	var back := R.restore({"number": 5, "moves": [3, 3, 2, 4]})
	expect(R.key(back) == R.key(st) and back["grid"] == st["grid"], "a saved game replays to the same state")
	expect(R.restore({"number": 5.0, "moves": [3.0, 3.0]}).size() > 0, "float numbers from JSON are accepted")
	var bad: Array = [null, 5, "x", {}, {"number": 0, "moves": []}, {"number": 1, "moves": [7]}, {"number": 1, "moves": [-1]},
		{"number": 1, "moves": ["a"]}, {"number": 1, "moves": [3, 3, 3, 3, 3, 3, 3]}, {"number": 1, "moves": [0, 0, 1, 1, 2, 2, 3, 3]},
		{"number": NAN, "moves": []}, {"number": 1, "moves": null}, {"number": 1000000, "moves": []}]
	for b in bad:
		expect(not R.valid(b), "rejected: %s" % str(b))
	var long: Array = []
	long.resize(43)
	long.fill(0)
	expect(not R.valid({"number": 1, "moves": long}), "more than 42 moves is rejected")
	var rewound := R.rewind(st, 2)
	expect(rewound["moves"] == [3, 3] and rewound["turn"] == 1, "rewind replays the first n moves (undo)")
	expect(R.rewind(st, 0)["moves"].is_empty() and R.rewind(st, 99)["moves"] == st["moves"], "rewind clamps")
	var won := play(1, [0, 0, 1, 1, 2, 2, 3])
	var unwon := R.rewind(won, 6)
	expect(not unwon["over"] and unwon["winner"] == 0 and unwon["line"].is_empty(), "undoing the winning move reopens the game")


func _bitboards() -> void:
	# The computer's bitboard test agrees with the grid rules on random playouts.
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var agree := true
	for g in 120:
		var st := R.new_game(g + 1)
		while not st["over"]:
			var legal := R.legal_cols(st)
			st = R.drop(st, legal[rng.randi_range(0, legal.size() - 1)])
			var mover: int = R.other(st["turn"]) if not st["over"] else st["winner"]
			var b := AI.bits(R.new_game(st["number"]))
			# Mover's discs as a bitboard, from the grid.
			var pos := 0
			for r in 6:
				for c in 7:
					if st["grid"][r * 7 + c] == mover and mover != 0:
						pos |= 1 << (7 * c + (5 - r))
			var win_here := AI.align(pos)
			if win_here != (st["over"] and st["winner"] == mover and mover != 0):
				agree = false
			if b.is_empty():
				agree = false
	expect(agree, "bitboard four-detection agrees with the grid rules on 120 random games")
	var e := R.new_game(1)
	expect(AI.bits(e) == [0, 0, 0], "an empty board has empty bitboards")
	expect(AI.win_cells(0, 0) == 0, "no threats on an empty board")


func _ai_tactics() -> void:
	var win_now := play(1, [0, 0, 1, 1, 2, 2])  # player 1 wins in column 3
	var block_now := play(1, [6, 0, 6, 1, 4, 2])  # player 1 to move; player 2 threatens column 3 (0,1,2 bottom)
	for lv in 3:
		expect(AI.pick(win_now, lv) == 3, "level %d takes a win in one" % lv)
		expect(AI.pick(block_now, lv) == 3, "level %d blocks a loss in one" % lv)
	# Player 1 holds the bottom of columns 2 and 3; player 2 holds 0 and 6. Column 4 makes an unstoppable open three.
	var fork := play(1, [2, 0, 3, 6])
	expect(AI.pick(fork, 1) == 4, "medium finds the open three that cannot be stopped")
	expect(AI.pick(fork, 2) == 4, "hard finds the open three that cannot be stopped")
	var full_col := play(1, [3, 3, 3, 3, 3, 3])
	for lv in 3:
		var pick := AI.pick(full_col, lv)
		expect(pick >= 0 and pick != 3 and R.can_drop(full_col, pick), "level %d never picks a full column (%d)" % [lv, pick])
	expect(AI.pick(play(1, [0, 0, 1, 1, 2, 2, 3]), 2) == -1, "no pick once the game is over")
	var a := play(9, [3, 2, 4])
	expect(AI.pick(a, 0) == AI.pick(a, 0) and AI.pick(a, 2) == AI.pick(a, 2) and AI.pick(a, 1) == AI.pick(a, 1), "every level is deterministic for a given game")
	var opening := AI.pick(R.new_game(1), 2)
	expect(opening == 3, "hard opens in the middle")
	var hint := AI.hint(win_now)
	expect(hint["col"] == 3 and String(hint["why"]).contains("wins"), "the hint finds the win and says why: %s" % hint["why"])
	var hb := AI.hint(block_now)
	expect(hb["col"] == 3 and String(hb["why"]).contains("stops"), "the hint blocks and says why: %s" % hb["why"])
	var h0 := AI.hint(R.new_game(1))
	expect(h0["col"] in range(7) and String(h0["why"]).length() > 12, "a hint on an empty board still explains itself: %s" % h0["why"])
	expect(AI.hint(play(1, [0, 0, 1, 1, 2, 2, 3]))["col"] == -1, "no hint after the game")


## Plays `lv_a` as player 1 against `lv_b`, and returns the winner (0 = draw).
func _duel(number: int, lv_p1: int, lv_p2: int) -> int:
	var st := R.new_game(number)
	while not st["over"]:
		var lv := lv_p1 if st["turn"] == 1 else lv_p2
		var c := AI.pick(st, lv)
		if not R.can_drop(st, c):
			expect(false, "illegal pick %d in duel" % c)
			return -1
		st = R.drop(st, c)
	return st["winner"]


func _ai_levels() -> void:
	var hard_wins := 0
	var hard_losses := 0
	var med_wins := 0
	var med_losses := 0
	var games := 8
	for g in games:
		var n := g + 1
		var hard_is_1 := n % 2 == 1
		var w := _duel(n, 2 if hard_is_1 else 0, 0 if hard_is_1 else 2)
		if w == (1 if hard_is_1 else 2):
			hard_wins += 1
		elif w != 0:
			hard_losses += 1
		var m := _duel(n, 1 if hard_is_1 else 0, 0 if hard_is_1 else 1)
		if m == (1 if hard_is_1 else 2):
			med_wins += 1
		elif m != 0:
			med_losses += 1
	expect(hard_wins == games and hard_losses == 0, "hard beats easy in all %d games (won %d, lost %d)" % [games, hard_wins, hard_losses])
	expect(med_wins >= games - 1 and med_wins > med_losses, "medium beats easy in nearly every game (won %d, lost %d)" % [med_wins, med_losses])
	var hm := 0
	var mh := 0
	for n in [1, 2, 3, 4]:
		var w := _duel(n, 2, 1)
		if w == 1:
			hm += 1
		elif w == 2:
			mh += 1
		var w2 := _duel(n, 1, 2)
		if w2 == 2:
			hm += 1
		elif w2 == 1:
			mh += 1
	expect(hm >= mh, "hard scores at least as well as medium (hard won %d, medium won %d of 8)" % [hm, mh])
	print("levels: hard v easy %d-%d, medium v easy %d-%d, hard v medium %d-%d" % [hard_wins, hard_losses, med_wins, med_losses, hm, mh])
