extends SceneTree
## The danger figures and the hints that quote them: set boards, then thousands of random
## positions where every figure is counted again by trying each throw on the board, and every
## hint reason is checked against what the move really does.
const Rules = preload("res://scripts/rules.gd")
const Odds = preload("res://scripts/odds.gd")
const Hint = preload("res://scripts/hint.gd")
const AI = preload("res://scripts/ai.gd")

const POSITIONS := 5000
const KINDS := ["off", "capture", "rosette", "escape", "safe", "forward"]

var checks := 0
var failed := 0
var catch: Catch


class Catch extends Logger:
	var errors := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type != 1:
			errors += 1


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed <= 20:
			print("FAIL: " + message)


func _initialize() -> void:
	catch = Catch.new()
	OS.add_logger(catch)
	var sections := 0
	sections += _set_boards()
	sections += _move_boards()
	sections += _set_hints()
	sections += _random_positions()
	expect(sections == 4, "every section ran to its end (%d of 4)" % sections)
	expect(catch.errors == 0, "the engine reported no error (%d)" % catch.errors)
	print("test_odds: %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)


# --- helpers ------------------------------------------------------------------------------

func board(a: Array, b: Array, turn: int = 0, options: Dictionary = {}) -> Dictionary:
	var s := Rules.new_game(options, turn)
	var n := int(s["options"]["pieces"])
	for side in 2:
		var given: Array = a if side == 0 else b
		var list: Array = []
		for i in n:
			list.append(given[i] if i < given.size() else 0)
		s["pieces"][side] = list
	return s


func thrown(s: Dictionary, value: int) -> Dictionary:
	return Rules.set_throw(s, value)["state"]


## Sixteenths counted the long way: give the other side the board, try each throw, and see
## whether any legal move lands on the piece's square in the shared row.
func counted(state: Dictionary, side: int, pos: int) -> int:
	if pos < 5 or pos > 12:
		return 0
	var probe := state.duplicate(true)
	probe["turn"] = 1 - side
	probe["throw"] = -1
	probe["winner"] = -1
	var total := 0
	for value in [1, 2, 3, 4]:
		var after: Dictionary = Rules.set_throw(probe, value)["state"]
		for m: Dictionary in Rules.legal_moves(after):
			if m["to"] == pos:
				total += [1, 4, 6, 4, 1][value]
				break
	return total


# --- set boards ---------------------------------------------------------------------------

func _set_boards() -> int:
	# One attacker at each distance.
	for pair in [[1, 4], [2, 6], [3, 4], [4, 1]]:
		var s := board([10], [10 - pair[0]])
		expect(Odds.hit_chance(s, 0, 10) == pair[1], "%d behind: %d in 16" % [pair[0], pair[1]])
		var t := board([10 - pair[0]], [10])
		expect(Odds.hit_chance(t, 1, 10) == pair[1], "the same for side 1")
	expect(Odds.hit_chance(board([10], [5]), 0, 10) == 0, "five behind cannot reach")
	expect(Odds.hit_chance(board([10], [11, 12]), 0, 10) == 0, "pieces ahead cannot reach")
	expect(Odds.hit_chance(board([11], [10, 9, 8, 7]), 0, 11) == 15, "four attackers: 15 in 16")
	# Own squares are out of reach.
	for pos in [1, 2, 3, 4, 13, 14]:
		expect(Odds.hit_chance(board([pos], [1, 12, 9]), 0, pos) == 0, "own square %d cannot be hit" % pos)
	expect(Odds.hit_chance(board([15], [12, 11]), 0, 15) == 0 and Odds.hit_chance(board([], [1]), 0, 0) == 0, "waiting and borne off cannot be hit")
	# Attackers still on their own squares reach into the shared row; waiting ones do not.
	expect(Odds.hit_chance(board([5], [4]), 0, 5) == 4, "from their fourth square")
	expect(Odds.hit_chance(board([5], [3, 1]), 0, 5) == 7, "two of theirs on their own squares")
	expect(Odds.hit_chance(board([5], []), 0, 5) == 0, "waiting pieces cannot reach the shared row")
	# The middle rosette.
	expect(Odds.hit_chance(board([8], [6, 7]), 0, 8) == 0, "safe on the middle rosette")
	expect(Odds.hit_chance(board([8], [6, 7], 0, {"safe_middle": false}), 0, 8) == 10, "not safe with the switch off")
	return 1


func _move_boards() -> int:
	expect(Odds.after(thrown(board([13], [12]), 2), 13) == 0, "bearing off: nothing can hit")
	expect(Odds.after(thrown(board([6], [5]), 2), 6) == 0, "onto the safe middle rosette")
	expect(Odds.after(thrown(board([6], [5], 0, {"safe_middle": false}), 2), 6) == 4, "3 behind after moving to 8")
	expect(Odds.after(thrown(board([3], [4, 5]), 4), 3) == 10, "to 7: theirs on 4 needs a 3 (4), theirs on 5 needs a 2 (6)")
	# A capture takes the attacker off the board before counting.
	expect(Odds.after(thrown(board([5], [7]), 2), 5) == 0, "the captured piece cannot strike back")
	expect(Odds.after(thrown(board([5], [7, 6]), 2), 5) == 4, "the piece behind still can")
	expect(Odds.after(thrown(board([], [3]), 2), 0) == 0, "entering stays at home")
	# A rosette landing: the mover throws again, the figure is still their next throw.
	var s := thrown(board([12], [10]), 2)
	expect(Odds.after(s, 12) == 0, "onto their own 14")
	expect(Odds.after(s, 3) == -1 and Odds.after(Rules.new_game(), 0) == -1, "no figure for a move that is not open")
	var before := s.duplicate(true)
	Odds.after(s, 12)
	expect(s == before, "nothing is moved")
	return 1


func _set_hints() -> int:
	var off := Hint.for_state(thrown(board([14, 15, 15, 15, 15, 15, 15], [10]), 1))
	expect(off == {"from": 14, "reason_key": "off", "reason_args": {}}, "off: %s" % str(off))
	var none := {"from": -1, "reason_key": "", "reason_args": {}}
	expect(Hint.for_state(Rules.new_game()) == none, "nothing to hint before a throw")
	expect(Hint.reason_for(thrown(board([3], []), 2), 7) == none, "no reason for a move that is not open")
	var s := thrown(board([10, 1], [12, 8]), 2)
	expect(Hint.reason_for(s, 10)["reason_key"] == "capture", "capture")
	expect(Hint.reason_for(thrown(board([2], []), 2), 2)["reason_key"] == "rosette", "rosette")
	var e := Hint.reason_for(thrown(board([12], [11]), 1), 12)
	expect(e == {"from": 12, "reason_key": "escape", "reason_args": {"before": 4, "after": 0}}, "escape: %s" % str(e))
	expect(Hint.reason_for(thrown(board([], []), 2), 0)["reason_key"] == "safe", "entering lands out of reach")
	# Forward: on the open row, still within reach, and no better than before.
	var f := Hint.reason_for(thrown(board([5], [4]), 2), 5)
	expect(f["reason_key"] == "forward", "forward: %s" % str(f))
	return 1


# --- random positions ----------------------------------------------------------------------

func _random_positions() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270102
	var seen := 0
	var game := 0
	var found := {}
	var picked := {}
	var odds_checks := 0
	var nonzero := 0
	while seen < POSITIONS:
		var s := Rules.new_game({"pieces": 5 if game % 3 == 2 else 7, "safe_middle": game % 4 != 3}, game % 2)
		game += 1
		while s["winner"] < 0 and seen < POSITIONS:
			var bits := rng.randi()
			s = Rules.set_throw(s, (bits & 1) + ((bits >> 1) & 1) + ((bits >> 2) & 1) + ((bits >> 3) & 1))["state"]
			if s["throw"] < 0:
				continue
			seen += 1
			# Every piece's figure, both sides.
			for side in 2:
				for pos: int in s["pieces"][side]:
					var got := Odds.hit_chance(s, side, pos)
					var want := counted(s, side, pos)
					odds_checks += 1
					nonzero += int(want > 0)
					if got != want:
						expect(false, "hit_chance %d, counted %d (side %d on %d, %s)" % [got, want, side, pos, str(s["pieces"])])
			var moves := Rules.legal_moves(s)
			for m: Dictionary in moves:
				var reason := Hint.reason_for(s, m["from"])
				_check_reason(s, m, reason)
				found[reason["reason_key"]] = int(found.get(reason["reason_key"], 0)) + 1
			var hint := Hint.for_state(s)
			var chosen := AI.choose(Rules.view(s), AI.SHARP)
			expect(hint["from"] == chosen, "the hint is the sharp player's move")
			expect(hint == Hint.reason_for(s, chosen), "with that move's reason")
			picked[hint["reason_key"]] = int(picked.get(hint["reason_key"], 0)) + 1
			s = Rules.move(s, moves[rng.randi_range(0, moves.size() - 1)]["from"])["state"]
	checks += odds_checks
	expect(odds_checks >= POSITIONS * 10 and nonzero > POSITIONS, "many figures counted, many above zero (%d, %d)" % [odds_checks, nonzero])
	for kind: String in KINDS:
		expect(int(found.get(kind, 0)) > 100, "the reason '%s' was checked many times (%d)" % [kind, int(found.get(kind, 0))])
		expect(int(picked.get(kind, 0)) > 0, "the reason '%s' was given as a hint (%d)" % [kind, int(picked.get(kind, 0))])
	print("  %d positions, %d figures (%d above zero); reasons over all moves %s; in hints %s" % [seen, odds_checks, nonzero, str(found), str(picked)])
	return 1


## Is what the reason says true of this move? The earlier reasons in the list take precedence.
func _check_reason(s: Dictionary, m: Dictionary, reason: Dictionary) -> void:
	var side: int = s["turn"]
	var from: int = m["from"]
	var to: int = m["to"]
	var done: Dictionary = Rules.move(s, from)["state"]
	var waiting_before := Rules.count_at(s, 1 - side, 0)
	var off := to == 15 and Rules.count_at(done, side, 15) == Rules.count_at(s, side, 15) + 1
	var capture := Rules.count_at(done, 1 - side, 0) == waiting_before + 1
	var rosette := to in [4, 8, 14]
	# An extra throw really follows a rosette.
	if rosette and (done["turn"] != side or done["winner"] >= 0):
		expect(false, "a rosette move gives another throw")
	var before := counted(s, side, from)
	var after := counted(done, side, to) if to < 15 else 0
	var want := "forward"
	var args := {}
	if off:
		want = "off"
	elif capture:
		want = "capture"
	elif rosette:
		want = "rosette"
	elif before > after:
		want = "escape"
		args = {"before": before, "after": after}
	elif after == 0:
		want = "safe"
	expect(reason["from"] == from and reason["reason_key"] == want and reason["reason_args"] == args,
		"reason %s, wanted %s %s (from %d, %s)" % [str(reason), want, str(args), from, str(s["pieces"])])
	expect(Odds.after(s, from) == after, "after() is the figure on the board after the move")
