extends SceneTree
## The computer: legal, finite, honest about what it leaves, stronger level by level, exact
## in the last hedges (against an independent solver), and inside its time budget.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const BUDGET_MS := 250.0
var checks := 0
var failures := 0
var slowest := 0.0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_exact()
	_double_cross()
	var a := _series("steady", "gentle", 5, 24)
	var b := _series("sharp", "steady", 5, 24)
	var c := _series("sharp", "steady", 7, 6)
	_series("gentle", "gentle", 4, 8)
	_series("sharp", "sharp", 6, 6)
	print("win rate: steady over gentle %.2f, sharp over steady %.2f (5x5) %.2f (7x7)" % [a, b, c])
	expect(a >= 0.75, "steady beats gentle (%.2f)" % a)
	expect(b >= 0.75, "sharp beats steady (%.2f)" % b)
	expect(slowest <= BUDGET_MS, "slowest choice %.0f ms within %.0f ms" % [slowest, BUDGET_MS])
	print("ai checks=%d failures=%d slowest=%.0fms" % [checks, failures, slowest])
	quit(1 if failures > 0 else 0)


func _pick(st: Dictionary, level: String, rng: RandomNumberGenerator) -> Dictionary:
	var t := Time.get_ticks_usec()
	var p := AI.choose(st["n"], st["drawn"], level, rng)
	slowest = maxf(slowest, (Time.get_ticks_usec() - t) / 1000.0)
	return p


## Share of games the first level wins (a tie counts half). Checks every move on the way.
func _series(x: String, y: String, n: int, games: int) -> float:
	var won := 0.0
	for g in games:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + g
		var st := R.new_game(n, g % 2)
		while not R.is_over(st):
			var p := _pick(st, x if st["turn"] == 0 else y, rng)
			if not R.can_play(st, p.get("edge", -1)):
				expect(false, "%s made an illegal move" % x)
				return 0.0
			var closing := R.closes(n, st["drawn"], p["edge"]).size()
			expect((p["kind"] == "take") == (closing > 0), "take means a field closes")
			if p["kind"] == "safe":
				expect(R.gives(n, st["drawn"], p["edge"]) == 0, "safe gives nothing")
			if p["kind"] == "leave":
				var given := R.gives(n, st["drawn"], p["edge"])
				expect(p["count"] >= 2 and given >= 1, "a gift is counted (%d)" % p["count"])
			st = R.play(st, p["edge"])
		won += 1.0 if R.winner(st) == 0 else (0.5 if R.winner(st) == -1 else 0.0)
	return won / games


## Plain recursive minimax over real states: shares no code with AI.solve.
func _brute(st: Dictionary, memo: Dictionary) -> int:
	if R.is_over(st):
		return 0
	var key: PackedByteArray = st["drawn"]
	if memo.has(key):
		return memo[key]
	var me: int = st["turn"]
	var best := -1000
	for e in R.open_edges(st):
		var nx := R.play(st, e)
		var gain: int = nx["score"][me] - st["score"][me]
		best = maxi(best, gain + _brute(nx, memo) if nx["turn"] == me else gain - _brute(nx, memo))
	memo[key] = best
	return best


func _exact() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for g in 40:
		var st := R.new_game(4 if g % 2 == 0 else 5, 0)
		var left := 6 + g % 4
		while R.open_edges(st).size() > left:
			var open := R.open_edges(st)
			# Half the positions come from sensible play, so lanes appear.
			var e: int = open[rng.randi() % open.size()] if g % 4 < 2 else int(AI.choose(st["n"], st["drawn"], "steady", rng)["edge"])
			st = R.play(st, e)
		var memo := {}
		var value := _brute(st, memo)
		var me: int = st["turn"]
		var p := _pick(st, "sharp", rng)
		var nx := R.play(st, p["edge"])
		var gain: int = nx["score"][me] - st["score"][me]
		var got := gain + _brute(nx, memo) if nx["turn"] == me else gain - _brute(nx, memo)
		expect(got == value, "position %d: the sharp choice keeps the best result (%d, best %d)" % [g, got, value])


## A 7x7 with seven open rows: after the first is opened the sharp level should take five,
## leave two and win the rest.
func _double_cross() -> void:
	var n := 7
	var st := R.new_game(n, 1)
	for r in n + 1:
		for c in n:
			st = R.play(st, r * n + c)
	if st["turn"] == 1:
		st = R.replay(n, 0, st["log"])
	var opened := R.edge_count(n) / 2
	st = R.play(st, opened)
	expect(st["turn"] == 1, "the computer is to move")
	var rng := RandomNumberGenerator.new()
	var took := 0
	var left := {}
	while st["turn"] == 1 and not R.is_over(st):
		var p := _pick(st, "sharp", rng)
		if p["kind"] == "take":
			took += p["count"]
		else:
			left = p
		st = R.play(st, p["edge"])
	expect(took == 5 and left.get("kind") == "leave" and left.get("count") == 2, "takes five and leaves two (%d, %s)" % [took, left])
	expect(left.get("lane") == 7, "and says what it is after (%s)" % left)
