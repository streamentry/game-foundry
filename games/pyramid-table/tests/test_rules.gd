extends SceneTree
## Pure rules: deal, pyramid structure, exposure, pairs to 13, kings, stock, waste, recycle
## limits, win, stuck, undo and the solver.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## A state with only the listed pyramid slots filled: {index: card}.
func mk(pyr: Dictionary, stock: Array = [], waste: Array = [], passes: int = 3) -> Dictionary:
	var slots: Array = []
	for i in R.PYR:
		slots.append(pyr.get(i, -1))
	return {"pyr": slots, "stock": stock, "waste": waste, "passes": passes}


func _initialize() -> void:
	# ── deal and structure ──
	var st := R.deal(1)
	expect((st["pyr"] as Array).size() == 28 and (st["stock"] as Array).size() == 24, "a deal is 28 in the pyramid and 24 in the stock")
	expect((st["waste"] as Array).is_empty() and st["passes"] == 3, "waste starts empty with three passes")
	var seen := {}
	for c in st["pyr"]:
		seen[c] = true
	for c in st["stock"]:
		seen[c] = true
	expect(seen.size() == 52, "all 52 cards are distinct")
	expect(R.deal(5)["pyr"] == R.deal(5)["pyr"], "a deal number is repeatable")
	expect(R.deal(5)["pyr"] != R.deal(6)["pyr"], "different numbers differ")
	expect(R.row_of(0) == 0 and R.row_of(1) == 1 and R.row_of(2) == 1 and R.row_of(27) == 6, "row of an index")
	expect(R.idx_of(6, 0) == 21 and R.idx_of(3, 2) == 8, "index of a row and column")
	expect(R.children(0) == [1, 2] and R.children(4) == [7, 8] and R.children(21).is_empty(), "each card is overlapped by two below")
	var rows_ok := true
	for r in R.ROWS:
		rows_ok = rows_ok and R.idx_of(r, r) == R.idx_of(r + 1, 0) - 1
	expect(rows_ok, "row r holds r+1 cards")
	# ── exposure ──
	var exposed_now: Array = []
	for i in R.PYR:
		if R.exposed(st, i):
			exposed_now.append(i)
	expect(exposed_now == [21, 22, 23, 24, 25, 26, 27], "only the bottom row is free at the start")
	var half := R.copy(st)
	half["pyr"][3] = -1
	expect(not R.exposed(half, 1), "a card with one child left stays covered")
	half["pyr"][4] = -1
	expect(R.exposed(half, 1), "a card with both children gone is free")
	expect(not R.exposed(half, 3), "a removed slot is not exposed")
	expect(not R.exposed(st, R.WASTE), "an empty waste has nothing to play")
	# ── pairs and kings ──
	var p := mk({21: 5, 22: 6, 23: 7, 24: 8})  # 6C 7C 8C 9C
	expect(R.value(5) == 6 and R.value(0) == 1 and R.value(12) == 13 and R.value(10) == 11, "A=1, J=11, K=13")
	expect(R.can_pair(p, 21, 22), "6 + 7 = 13")
	expect(not R.can_pair(p, 21, 23), "6 + 8 is 14")
	expect(not R.can_pair(p, 21, 21), "a card does not pair with itself")
	var covered := mk({0: 0, 1: 11, 3: 20})  # ace, queen, and a card on the queen
	expect(not R.can_pair(covered, 0, 1), "a covered card cannot pair")
	var free_ace := mk({0: 0, 1: 11})
	expect(not R.can_pair(free_ace, 0, 1), "the top card stays covered while row two stands")
	var pair_after := mk({1: 0, 2: 11})
	expect(R.can_pair(pair_after, 1, 2), "ace + queen = 13 when both are free")
	expect(R.can_king(mk({21: 12}), 21), "a free king goes alone")
	expect(not R.can_king(mk({21: 11}), 21), "a queen is not removed alone")
	expect(not R.can_king(mk({0: 12, 1: 4}), 0), "a covered king cannot go")
	var kk := R.apply(mk({21: 12, 22: 3}), {"kind": "king", "a": 21})
	expect(kk["pyr"][21] == -1 and kk["pyr"][22] == 3, "removing a king leaves the rest")
	# ── stock, waste, recycle ──
	var s := mk({21: 5}, [10, 11, 6], [])  # stock top is the 7 of clubs (card 6)
	expect(R.can_draw(s) and not R.can_recycle(s), "a stocked deal can turn a card")
	var d := R.apply(s, {"kind": "draw"})
	expect(d["waste"] == [6] and d["stock"] == [10, 11], "drawing moves the top stock card to the waste")
	expect(s["stock"] == [10, 11, 6] and (s["waste"] as Array).is_empty(), "apply leaves the old state alone")
	expect(R.exposed(d, R.WASTE) and R.card_at(d, R.WASTE) == 6, "the waste top is in play")
	expect(R.can_pair(d, 21, R.WASTE), "the waste top pairs with a free pyramid card")
	var gone := R.apply(d, {"kind": "pair", "a": 21, "b": R.WASTE})
	expect(gone["pyr"][21] == -1 and (gone["waste"] as Array).is_empty(), "a waste card leaves the waste when paired")
	var empty_stock := mk({21: 5}, [], [10, 11, 6], 3)
	expect(not R.can_draw(empty_stock) and R.can_recycle(empty_stock), "an empty stock with waste can recycle")
	var rc := R.apply(empty_stock, {"kind": "recycle"})
	expect(rc["passes"] == 2 and (rc["waste"] as Array).is_empty(), "a recycle uses a pass and clears the waste")
	expect(R.apply(rc, {"kind": "draw"})["waste"] == [10], "the first card turned again is the first one turned before")
	expect(not R.can_recycle(mk({}, [], [1], 1)), "no recycle on the last pass")
	expect(not R.can_recycle(mk({}, [], [], 3)), "nothing to recycle without waste")
	var passes := 0
	var cur := R.deal(2)
	while true:
		while R.can_draw(cur):
			cur = R.apply(cur, {"kind": "draw"})
		if not R.can_recycle(cur):
			break
		cur = R.apply(cur, {"kind": "recycle"})
		passes += 1
	expect(passes == 2, "the stock can be recycled twice: three passes in all")
	# ── win and stuck ──
	expect(R.won(mk({})) and not R.won(mk({27: 1})), "an empty pyramid is a win")
	expect(R.pyramid_left(R.deal(3)) == 28, "28 cards stand at the start")
	var dead := mk({21: 1, 22: 2, 23: 3}, [], [4], 1)  # 2,3,4 and 5: no pair of 13
	expect(R.stuck(dead), "no pair, no stock and no pass left is stuck")
	expect(not R.stuck(mk({21: 1, 22: 2, 23: 3}, [4], [], 1)), "a card left in the stock is not stuck")
	expect(not R.stuck(mk({21: 1, 22: 2, 23: 3}, [], [4], 2)), "a pass left is not stuck")
	expect(not R.stuck(mk({21: 5, 22: 6}, [], [], 1)), "a pair means not stuck")
	expect(not R.stuck(mk({})), "a won pyramid is not stuck")
	var sd := R.stuck_deal(1)
	expect(sd > 0 and R.stuck(R.exhaust(R.deal(sd))), "a real deal can end stuck")
	expect(not R.stuck(R.deal(sd)), "a fresh deal is never stuck")
	# ── undo round trip ──
	var before := R.deal(4)
	var key0 := R.key(before)
	var after: Dictionary = before
	for m in [{"kind": "draw"}, {"kind": "draw"}]:
		after = R.apply(after, m)
	expect(R.key(before) == key0 and R.key(after) != key0, "apply returns a new state each time")
	var snapshots: Array = [R.copy(before)]
	var walk := before
	for m in [{"kind": "draw"}, {"kind": "draw"}, {"kind": "draw"}]:
		snapshots.append(R.copy(walk))
		walk = R.apply(walk, m)
	var back: Dictionary = walk
	while not snapshots.is_empty() and R.key(back) != key0:
		back = snapshots.pop_back()
	expect(R.key(back) == key0, "stepping back through saved states restores the deal")
	# ── hint choice ──
	var hint_state := mk({15: 3, 21: 5, 22: 6, 27: 12})  # 6 + 7 uncover the card above; a lone king elsewhere
	var best := R.best_move(hint_state)
	expect(not best.is_empty() and R.can_move(hint_state, best), "the best move is legal")
	expect(best["kind"] == "pair" and R.uncovered(hint_state, best) == 1, "the hint prefers the pair that uncovers a card")
	expect(R.best_move(mk({}, [4], [], 3))["kind"] == "draw", "with no removal the hint turns the stock")
	expect(R.best_move(mk({27: 1}, [], [], 1)).is_empty(), "no best move when stuck")
	# ── validation ──
	expect(R.valid(R.deal(1)) and R.valid(R.normalised(JSON.parse_string(JSON.stringify(R.deal(1))))), "a deal and its JSON round trip are valid")
	expect(not R.valid({"pyr": [], "stock": [], "waste": [], "passes": 3}), "a short pyramid is invalid")
	var dup := R.deal(1)
	dup["stock"][0] = dup["pyr"][0]
	expect(not R.valid(dup), "a repeated card is invalid")
	var bad_passes := R.deal(1)
	bad_passes["passes"] = 9
	expect(not R.valid(bad_passes), "four or more passes are invalid")
	expect(not R.valid("nonsense") and not R.valid(null), "non-dictionaries are invalid")
	# ── solver ──
	var solved := 0
	for number in [5, 9]:
		var start := R.deal(number)
		var line := R.solve(start, 20000)
		var cursor := start
		var ok := not line.is_empty()
		for mv in line:
			if not R.can_move(cursor, mv):
				ok = false
				break
			cursor = R.apply(cursor, mv)
		expect(ok and R.won(cursor), "deal %d: the found line is legal and clears the pyramid" % number)
		solved += 1 if ok else 0
	expect(solved == 2, "the solver clears both sample deals")
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
