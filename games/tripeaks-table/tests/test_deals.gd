extends SceneTree
## Every deal the game offers can be won. The list of deals without a winning line is checked
## against the solver both ways, the solver is checked against a plain search that shares no code
## with it, and the numbered and daily deals only ever lead to winnable ones.
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const Deals = preload("res://scripts/deals.gd")
const Unwinnable = preload("res://scripts/unwinnable.gd")
const ALL := 1 << 40
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## The slow, obvious way: try every legal move the rules allow, remembering seen positions.
func _plain(st: Dictionary, seen: Dictionary) -> bool:
	if R.won(st):
		return true
	var key := "%s|%d|%d" % [st["tab"], (st["stock"] as Array).size(), R.top(st)]
	if seen.has(key):
		return false
	seen[key] = true
	for m in R.legal_moves(st):
		if _plain(R.apply(st, m), seen):
			return true
	return false


func _wins(start: Dictionary, line: Array) -> bool:
	var cur := start
	for m in line:
		if not R.can_move(cur, m):
			return false
		cur = R.apply(cur, m)
	return R.won(cur)


func _initialize() -> void:
	var lost: Array = Unwinnable.DEALS
	# Offered deals: every one of the first 60, and 140 more from the whole range.
	var rng := RandomNumberGenerator.new()
	rng.seed = 26
	var sample: Array = range(1, 61)
	for i in 140:
		sample.append(rng.randi_range(61, Unwinnable.CHECKED_TO))
	var wrong: Array = []
	for n in sample:
		var deal := R.deal(n)
		var solver := Solver.new(deal)
		var res := solver.search(deal, ALL)
		if Deals.winnable(n) != (res == Solver.WON) or (res == Solver.WON and not _wins(deal, solver.line)):
			wrong.append(n)
	expect(wrong.is_empty(), "the list agrees with the solver, and every line it finds wins: %s" % [wrong])
	# Left-out deals: a spread of them is lost for certain.
	var not_lost: Array = []
	for i in range(0, lost.size(), 12):
		var deal := R.deal(lost[i])
		if Solver.new(deal).search(deal, ALL) != Solver.LOST:
			not_lost.append(lost[i])
	expect(not_lost.is_empty(), "left-out deals have no winning line: %s" % [not_lost])
	# The solver against the plain search, from positions late in play (both answers occur).
	var tally := {true: 0, false: 0}
	var differ: Array = []
	for n in range(1, 41):
		var cur := R.deal(n)
		var solver := Solver.new(cur)
		for k in 26:
			var legal := R.legal_moves(cur)
			if legal.is_empty():
				break
			cur = R.apply(cur, legal[rng.randi() % legal.size()])
		var plain := _plain(cur, {})
		tally[plain] += 1
		if (solver.search(cur, ALL) == Solver.WON) != plain:
			differ.append(n)
	expect(differ.is_empty() and tally[true] > 3 and tally[false] > 3, "the solver agrees with a plain search (%s won and lost; differ: %s)" % [tally, differ])
	# A search that runs out says so, and small slices reach the same answer.
	var hard := R.deal(lost[0])
	var slow := Solver.new(hard)
	expect(slow.search(hard, 50) == Solver.UNSURE, "a cut-off search is unsure, never lost")
	var slices := 1
	var res := Solver.UNSURE
	while res == Solver.UNSURE and slices < 5000:
		slices += 1
		res = slow.search(hard, 2500)
	expect(res == Solver.LOST and slices > 5, "slices go on where the last one stopped (%d slices)" % slices)
	# Next and previous.
	expect(lost.has(39) and Deals.next_after(38) == 40 and Deals.previous_before(40) == 38, "deal 39 is skipped both ways")
	expect(Deals.next_after(Deals.NUMBERED) == 1 and Deals.next_after(900000) == 1, "after the last deal the numbers start again")
	expect(Deals.previous_before(1) == 1 and Deals.previous_before(900000) == Deals.NUMBERED, "there is always a deal before")
	var n := 1
	var count := 1
	while Deals.next_after(n) > n:
		n = Deals.next_after(n)
		count += 1
		if not Deals.winnable(n):
			wrong.append(n)
	expect(wrong.is_empty() and count == 4868, "walking Next deal meets only winnable deals (%d)" % count)
	# Daily deals.
	expect(Deals.day_index(2026, 12, 1) == 0 and Deals.day_index(2026, 12, 26) == 25 and Deals.day_index(2027, 1, 1) == 31, "dates count from 1 December 2026")
	expect(Deals.day_index(2028, 3, 1) - Deals.day_index(2028, 2, 28) == 2, "leap days count")
	var days := {}
	for d in 1000:
		days[Deals.daily(d)] = Deals.winnable(Deals.daily(d)) and Deals.daily(d) > Deals.NUMBERED
	expect(days.size() == 1000 and days.values().all(func(ok: bool) -> bool: return ok), "1,000 days, 1,000 different winnable deals outside the numbered ones")
	expect(Deals.winnable(Deals.daily(1000000)) and Deals.winnable(Deals.daily(-3)), "any date gets a deal")
	expect(Deals.mark([3, 1], 1) == [1, 3] and Deals.week([10, 12, 16], 16) == [true, false, true, false, false, false, true], "cleared days are marked once and shown by week")
	print("test_deals: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
