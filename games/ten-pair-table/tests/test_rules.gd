extends SceneTree
## Pure rules: matching, lines of sight (row, wrap, column, diagonal, through gaps), row
## collapse, Add rows, the spare add, undo by replay, saved-game validation, deterministic
## deals, and a solver check of the generator over 30 boards.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("rules watchdog")
		quit(1))
	call_deferred("_run")


## COLS wide rows from a compact list of rows (each an Array of digits, padded with 0).
func _grid(rows: Array) -> Array:
	var cells: Array = []
	for row in rows:
		for c in R.COLS:
			cells.append(row[c] if c < row.size() else 0)
	return cells


func _run() -> void:
	_geometry()
	_moves()
	_adds()
	_replay()
	_hints()
	_generator()
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _geometry() -> void:
	expect(R.matches(5, 5) and R.matches(3, 7) and R.matches(1, 9) and not R.matches(3, 6) and not R.matches(0, 0), "equal or sum to 10")
	var g := _grid([[5, 5, 1, 2, 3, 4, 6, 8], [3, 9, 7, 1, 1, 2, 2, 9]])
	expect(R.can_pair(g, 0, 1), "neighbours in a row pair")
	expect(R.can_pair(g, 1, 0), "pairing is symmetric")
	expect(not R.can_pair(g, 0, 0), "a tile does not pair with itself")
	expect(not R.can_pair(g, 0, 2), "unmatched digits do not pair")
	# row wrap: last of row 0 (8) with first of row 1... 8+3 no; use 8 and 2: build explicitly
	var w := _grid([[1, 2, 3, 4, 5, 6, 7, 2], [8, 1, 1, 1, 1, 1, 1, 1]])
	expect(R.can_pair(w, 7, 8), "end of a row wraps to the start of the next (2 + 8)")
	# gaps: cleared tiles in between are ignored in a row
	var gap := _grid([[4, 0, 0, 6, 1, 1, 1, 1]])
	expect(R.can_pair(gap, 0, 3), "cleared tiles between do not block a row")
	var blocked := _grid([[4, 2, 0, 6, 1, 1, 1, 1]])
	expect(not R.can_pair(blocked, 0, 3), "a live tile in between blocks")
	# columns
	var col2 := _grid([[2, 1, 1, 1, 1, 1, 1, 1], [0, 5, 5, 5, 5, 5, 5, 5], [0, 0, 0, 0, 0, 0, 0, 0], [8, 1, 1, 1, 1, 1, 1, 1]])
	expect(R.can_pair(col2, 0, 24), "a column pairs through cleared gaps (2 + 8)")
	var colb := _grid([[2, 1, 1, 1, 1, 1, 1, 1], [9, 5, 5, 5, 5, 5, 5, 5], [0, 0, 0, 0, 0, 0, 0, 0], [8, 1, 1, 1, 1, 1, 1, 1]])
	expect(not R.can_pair(colb, 0, 24), "a live tile in the column blocks it")
	# diagonals, both ways
	var dg := _grid([[3, 1, 1, 1, 1, 1, 1, 1], [2, 7, 2, 2, 2, 2, 2, 2], [4, 4, 5, 5, 5, 5, 5, 5]])
	expect(R.can_pair(dg, 0, 9), "down-right diagonal (3 + 7)")
	var dl := _grid([[1, 1, 6, 1, 1, 1, 1, 1], [2, 4, 2, 2, 2, 2, 2, 2]])
	expect(R.can_pair(dl, 2, 9), "down-left diagonal (6 + 4)")
	var dgap := _grid([[3, 1, 1, 1, 1, 1, 1, 1], [2, 0, 2, 2, 2, 2, 2, 2], [4, 4, 7, 5, 5, 5, 5, 5]])
	expect(R.can_pair(dgap, 0, 18), "a diagonal passes through a cleared tile (3 + 7)")
	var lone := _grid([[3, 1, 1, 1, 1, 1, 1, 1], [2, 2, 2, 2, 2, 2, 2, 2], [4, 4, 5, 7, 5, 5, 5, 5]])
	expect(not R.can_pair(lone, 0, 19), "tiles off any line do not pair")
	expect(R.legal_pairs(g).size() >= 3, "legal_pairs lists pairs")
	var seen := {}
	for p in R.legal_pairs(g):
		expect(p[0] < p[1] and R.can_pair(g, p[0], p[1]), "every listed pair is legal")
		expect(not seen.has("%d-%d" % p), "no pair is listed twice")
		seen["%d-%d" % p] = true
	# collapse
	var c := R.collapse(_grid([[0, 0, 0, 0, 0, 0, 0, 0], [1, 2, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0]]))
	expect(c.size() == R.COLS and c[0] == 1 and c[1] == 2, "fully cleared rows drop out")
	expect(R.collapse([0, 0, 0]).is_empty(), "an all-clear partial row drops out")


func _moves() -> void:
	var st := R.fresh(1, _grid([[5, 5, 1, 2, 3, 4, 6, 8], [3, 9, 7, 1, 1, 2, 2, 9]]))
	var before: Array = (st["cells"] as Array).duplicate()
	var nx := R.take(st, 0, 1)
	expect(st["cells"] == before and (st["moves"] as Array).is_empty(), "take never changes the original state")
	expect(not nx.is_empty() and nx["cells"][0] == 0 and nx["cells"][1] == 0 and R.remaining(nx) == 14, "take clears both tiles")
	expect(R.take(st, 0, 2).is_empty(), "an illegal take is refused")
	var empty_row := R.fresh(1, _grid([[5, 5, 0, 0, 0, 0, 0, 0], [3, 7, 0, 0, 0, 0, 0, 0]]))
	var one := R.take(empty_row, 0, 1)
	expect((one["cells"] as Array).size() == R.COLS, "a cleared row collapses (%d cells)" % (one["cells"] as Array).size())
	var done := R.take(one, 0, 1)
	expect(R.won(done) and (done["cells"] as Array).is_empty(), "clearing the last tiles wins")
	expect(not R.can_add(done) and not R.stuck(done), "a won board is neither stuck nor addable")


func _adds() -> void:
	var st := R.fresh(1, _grid([[1, 2, 3, 4, 5, 6, 7, 8]]))
	expect(R.stuck(st), "a lone row of non-pairs is stuck")
	expect(R.adds_left(st) == R.ADDS_MAX and R.can_add(st), "adds are available at the start")
	var a1 := R.add_rows(st)
	expect(a1["cells"] == [1, 2, 3, 4, 5, 6, 7, 8, 1, 2, 3, 4, 5, 6, 7, 8] and a1["adds"] == 1, "Add rows appends every remaining tile in order")
	expect(R.adds_left(a1) == R.ADDS_MAX - 1, "one add is used")
	# Skips cleared tiles
	var part := R.fresh(1, _grid([[1, 0, 3, 0, 5, 6, 7, 8]]))
	expect(R.add_rows(part)["cells"] == [1, 0, 3, 0, 5, 6, 7, 8, 1, 3, 5, 6, 7, 8], "cleared tiles are not copied")
	# Exhaust the adds, then the spare: only while stuck, only once.
	var s := R.fresh(1, _grid([[1, 2, 3, 4, 5, 6, 7, 8]]))
	s["adds"] = R.ADDS_MAX
	expect(R.stuck(s) and R.can_add(s), "with no adds left and no pairs, the spare add is offered")
	var sp := R.add_rows(s)
	expect(not sp.is_empty() and sp["spare"] == true and sp["adds"] == R.ADDS_MAX, "the spare add does not use a pip")
	expect(R.moves_last_is_spare(sp), "the spare add is recorded in the moves")
	expect(not R.can_add(sp) or not R.stuck(sp), "the spare is used up")
	var s2 := R.fresh(1, _grid([[5, 5, 1, 2, 3, 4, 6, 8]]))
	s2["adds"] = R.ADDS_MAX
	expect(not R.can_add(s2) and R.add_rows(s2).is_empty(), "no spare while a pair still exists")


func _replay() -> void:
	var st := R.deal(3)
	var h := R.hint(st)
	var s1 := R.take(st, h["a"], h["b"])
	var h2 := R.hint(s1)
	var s2 := R.take(s1, h2["a"], h2["b"])
	expect(R.undo(s2)["cells"] == s1["cells"] and R.undo(s2)["moves"] == s1["moves"], "undo is an exact replay")
	expect(R.undo(R.deal(3))["cells"] == R.deal(3)["cells"], "undo on a fresh board changes nothing")
	var again := R.replay(3, s2["moves"])
	expect(again["cells"] == s2["cells"], "replaying the moves reaches the same board")
	expect(R.replay(3, [[0, 0]]).is_empty(), "an illegal move list is rejected")
	expect(R.replay(3, [["x", 1]]).is_empty() and R.replay(3, [[1]]).is_empty() and R.replay(3, [5]).is_empty(), "malformed moves are rejected")
	expect(not R.valid(null) and not R.valid({}) and R.valid(st), "valid() checks the shape")
	# Unlimited undo: play many moves then undo them all.
	var sol := R.solve(R.deal(5)["cells"], R.WITNESS_ADDS, "top")
	var played := R.replay(5, sol["moves"])
	expect(R.won(played), "the witness solution replays to a win")
	var n := (played["moves"] as Array).size()
	var cur := played
	for i in n:
		cur = R.undo(cur)
	expect((cur["moves"] as Array).is_empty() and cur["cells"] == R.deal(5)["cells"], "undo can walk all %d moves back" % n)


func _hints() -> void:
	var st := R.fresh(1, _grid([[5, 5, 1, 2, 3, 4, 6, 8]]))
	var h := R.hint(st)
	expect(h["a"] == 0 and h["b"] == 1 and h["why"] == "5 and 5 are equal", "an equal pair is explained: %s" % h.get("why"))
	var t := R.fresh(1, _grid([[3, 7, 1, 2, 4, 4, 6, 8]]))
	expect(R.hint(t)["why"] == "3 + 7 make 10", "a sum pair is explained")
	var u := R.fresh(1, _grid([[7, 3, 1, 2, 4, 4, 6, 8]]))
	expect(R.hint(u)["why"] == "3 + 7 make 10", "the smaller digit is named first")
	expect(R.hint(R.fresh(1, _grid([[1, 2, 3, 4, 5, 6, 7, 8]]))).is_empty(), "no pair, no hint")
	for n in [1, 2, 3, 10, 99]:
		var d := R.deal(n)
		var hh := R.hint(d)
		expect(not hh.is_empty() and R.can_pair(d["cells"], hh["a"], hh["b"]), "board %d: the hint is a legal pair" % n)


func _generator() -> void:
	var a := R.deal(11)
	var b := R.deal(11)
	var c := R.deal(12)
	expect(a["cells"] == b["cells"], "a deal number always gives the same board")
	expect(a["cells"] != c["cells"], "different deal numbers differ")
	expect((a["cells"] as Array).size() == R.START_ROWS * R.COLS, "a board starts with %d tiles" % (R.START_ROWS * R.COLS))
	var in_range := true
	for v in a["cells"]:
		in_range = in_range and v >= 1 and v <= 9
	expect(in_range, "all digits are 1 to 9")
	var guaranteed := 0
	var other := {"bottom": 0, "random": 0}
	var raw_ok := 0
	var rng := RandomNumberGenerator.new()
	var opening := 99
	for n in range(1, 31):
		var cells: Array = R.deal(n)["cells"]
		opening = mini(opening, R.legal_pairs(cells).size())
		var s := R.solve(cells, R.WITNESS_ADDS, "top")
		if s["ok"] and R.won(R.replay(n, s["moves"])):
			guaranteed += 1
		for mode in ["bottom", "random"]:
			if R.solve(cells, R.WITNESS_ADDS, mode, n)["ok"]:
				other[mode] += 1
		rng.seed = n * 31 + 5
		if R.solve(R.random_cells(rng), R.WITNESS_ADDS, "top")["ok"]:
			raw_ok += 1
	expect(guaranteed == 30, "witness solver clears all 30 dealt boards with %d adds or fewer (%d/30), verified by replay" % [R.WITNESS_ADDS, guaranteed])
	expect(opening >= 3, "every opening has at least 3 pairs (min %d)" % opening)
	print("generator: witness (top-first greedy) %d/30; other greedy solvers on the same boards: bottom-first %d/30, random %d/30; unfiltered random boards, top-first greedy: %d/30 (all with at most %d adds)" % [guaranteed, other["bottom"], other["random"], raw_ok, R.WITNESS_ADDS])
	expect(other["bottom"] + other["random"] > 0, "other strategies also clear some boards")
