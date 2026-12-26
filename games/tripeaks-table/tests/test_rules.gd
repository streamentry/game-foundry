extends SceneTree
## Pure rules: the deal, the peak structure, neighbours and the Ace/King wrap,
## uncovering, drawing, winning, being stuck, undo round trips, saves and the solver.
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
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


## A synthetic state: only the listed positions hold cards (position -> card).
func _state(cards: Dictionary, pile: int, stock: Array = []) -> Dictionary:
	var tab: Array = []
	for i in R.TAB:
		tab.append(cards.get(i, -1))
	return {"tab": tab, "stock": stock, "waste": [pile], "run": 0}


func _replay(st: Dictionary, path: Array) -> Dictionary:
	var cur := st
	for m in path:
		if not R.can_move(cur, m):
			return {}
		cur = R.apply(cur, m)
	return cur


func _run() -> void:
	# ── the deal ────────────────────────────────────────────────────────────
	var d := R.deal(1)
	expect((d["tab"] as Array).size() == 28, "28 cards on the peaks")
	expect((d["stock"] as Array).size() == 23 and (d["waste"] as Array).size() == 1, "23 in the stock and 1 pile card (24 off the table)")
	var seen := {}
	for group in ["tab", "stock", "waste"]:
		for c in d[group]:
			seen[c] = true
	expect(seen.size() == 52, "the deal holds 52 distinct cards")
	var lo := 99
	var hi := -1
	for c in seen:
		lo = mini(lo, c)
		hi = maxi(hi, c)
	expect(lo == 0 and hi == 51, "card ids run 0 to 51")
	expect(R.key(R.deal(7)) == R.key(R.deal(7)), "the same number gives the same deal")
	expect(R.key(R.deal(7)) != R.key(R.deal(8)), "different numbers give different deals")
	expect(R.valid(d), "a fresh deal is a valid state")
	expect(int(d["run"]) == 0 and R.cleared(d) == 0 and not R.won(d), "a fresh deal has nothing cleared")

	# ── structure: rows of 3, 6, 9 and 10 ───────────────────────────────────
	var rows := [0, 0, 0, 0]
	for i in R.TAB:
		rows[R.ROW_OF[i]] += 1
	expect(rows == [3, 6, 9, 10], "rows hold 3, 6, 9 and 10 cards")
	var edges := 0
	var all_two := true
	for i in R.TAB:
		var cov: Array = R.covers(i)
		edges += cov.size()
		if R.ROW_OF[i] < 3 and cov.size() != 2:
			all_two = false
		if R.ROW_OF[i] == 3 and not cov.is_empty():
			all_two = false
	expect(all_two and edges == 36, "every upper card sits on two cards below, the bottom row on none")
	var exposed := 0
	for i in R.TAB:
		if R.exposed(d, i):
			exposed += 1
	expect(exposed == 10, "only the bottom row of 10 starts face up (%d)" % exposed)
	expect(R.parents(21).size() == 2 and R.parents(18).size() == 1, "a shared bottom card helps cover two cards, a corner one")

	# ── neighbours and the wrap ─────────────────────────────────────────────
	expect(R.adjacent(5, 6) and R.adjacent(6, 5), "6 and 7 are neighbours both ways")
	expect(R.adjacent(0, 12) and R.adjacent(12, 0), "Ace and King are neighbours")
	expect(R.adjacent(12, 11) and R.adjacent(0, 1), "King-Queen and Ace-2 are neighbours")
	expect(not R.adjacent(0, 2) and not R.adjacent(12, 1), "two apart is not a neighbour; the wrap does not continue")
	expect(not R.adjacent(0, 13), "the same rank is not a neighbour")
	expect(R.adjacent(13 + 4, 26 + 5), "suit does not matter")

	# ── playing and uncovering ──────────────────────────────────────────────
	var st := _state({27: 5}, 6)
	expect(R.can_play(st, 27) and R.can_move(st, {"t": "play", "i": 27}), "an open neighbour card can be played")
	expect(not R.can_play(_state({27: 8}, 6), 27), "a card that is not a neighbour cannot be played")
	var cover := _state({9: 10, 18: 3, 19: 11}, 9)
	expect(not R.exposed(cover, 9) and not R.can_play(cover, 9), "a covered card cannot be played even if it fits")
	cover["tab"][18] = -1
	expect(not R.exposed(cover, 9), "one cover removed still leaves the card covered")
	cover["tab"][19] = -1
	expect(R.exposed(cover, 9), "both covers removed uncovers the card")
	var two := _state({9: 10, 18: 3, 19: 3}, 4)
	expect(R.uncovers(two, 18) == 0, "clearing one of two covers uncovers nothing")
	two["tab"][19] = -1
	expect(R.uncovers(two, 18) == 1, "clearing the last cover uncovers one card")
	var before := R.key(st)
	var after := R.apply(st, {"t": "play", "i": 27})
	expect(R.key(st) == before, "apply leaves the old state alone")
	expect(after["tab"][27] == -1 and R.top(after) == 5 and int(after["run"]) == 1, "playing moves the card to the pile and starts a run")
	var wrap := _state({27: 0}, 12)
	expect(R.can_play(wrap, 27), "an Ace plays on a King")

	# ── the stock ───────────────────────────────────────────────────────────
	var drawn := R.apply(d, {"t": "draw"})
	expect((drawn["stock"] as Array).size() == 22 and (drawn["waste"] as Array).size() == 2, "drawing moves one card from stock to pile")
	expect(R.top(drawn) == d["stock"][22], "the last stock card is turned first")
	var run_state := R.apply(_state({26: 5, 27: 6}, 6, [30]), {"t": "play", "i": 26})
	expect(int(run_state["run"]) == 1, "a play adds to the run")
	expect(int(R.apply(run_state, {"t": "draw"})["run"]) == 0, "turning the stock ends the run")
	expect(not R.can_move(_state({}, 6), {"t": "draw"}), "an empty stock cannot be drawn")

	# ── hints and stuck ─────────────────────────────────────────────────────
	var pick := _state({19: 5, 9: 40, 27: 7}, 6)
	expect(R.best_play(pick) == 19 or R.best_play(pick) == 27, "best_play chooses a legal card")
	var rich := _state({9: 40, 18: -1, 19: 5, 27: 5}, 6)
	rich["tab"][18] = -1
	expect(R.best_play(rich) == 19, "best_play prefers the card that uncovers one")
	expect(R.best_play(_state({27: 9}, 6)) == -1, "best_play finds nothing when nothing fits")
	var dead := _state({27: 9}, 6)
	expect(R.stuck(dead) and R.legal_moves(dead).is_empty(), "empty stock and no fit is stuck")
	var alive := _state({27: 9}, 6, [3])
	expect(not R.stuck(alive) and R.legal_moves(alive).size() == 1, "a stock card means not stuck")
	expect(not R.stuck(_state({}, 6)) and R.won(_state({}, 6)), "a cleared table is won, not stuck")

	# ── undo round trip ─────────────────────────────────────────────────────
	var start := R.deal(3)
	var path := Solver.solve(start)
	expect(not path.is_empty(), "the solver finds a line on deal 3")
	var history: Array = []
	var cur := start
	for m in path.slice(0, 20):
		history.append(R.copy(cur))
		cur = R.apply(cur, m)
	while not history.is_empty():
		cur = history.pop_back()
	expect(R.key(cur) == R.key(start), "undoing every move restores the deal exactly")

	# ── the solver and a win ────────────────────────────────────────────────
	var end := _replay(start, path)
	expect(not end.is_empty() and R.won(end), "the solver's line is legal and clears the table")
	expect(R.valid(end), "a won state is still valid (cleared cards sit on the pile)")
	var solved := 0
	for n in range(1, 13):
		var s := R.deal(n)
		var line := Solver.solve(s)
		var final := _replay(s, line)
		if not line.is_empty() and not final.is_empty() and R.won(final):
			solved += 1
	expect(solved >= 10, "the solver clears at least 10 of the first 12 deals (%d)" % solved)
	var lost := R.autoplay(R.deal(1))
	var lost_end := _replay(R.deal(1), lost)
	expect(not lost.is_empty() and R.stuck(lost_end) and not R.won(lost_end), "greedy play on deal 1 ends stuck")

	# ── saves ───────────────────────────────────────────────────────────────
	var json: Variant = JSON.parse_string(JSON.stringify(cur))
	expect(R.valid(json), "a state survives a JSON round trip")
	expect(R.key(R.normalised(json)) == R.key(cur), "normalised restores ints exactly")
	var bad := R.copy(d)
	bad["stock"][0] = bad["tab"][0]
	expect(not R.valid(bad), "a duplicated card is rejected")
	var short := R.copy(d)
	short["tab"].pop_back()
	expect(not R.valid(short), "a short tableau is rejected")
	var weird := R.copy(d)
	weird["tab"][0] = 99
	expect(not R.valid(weird), "a card above 51 is rejected")
	var nan := R.copy(d)
	nan["run"] = NAN
	expect(not R.valid(nan), "a NaN run is rejected")
	expect(not R.valid(null) and not R.valid({"tab": [1]}), "junk is rejected")
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
