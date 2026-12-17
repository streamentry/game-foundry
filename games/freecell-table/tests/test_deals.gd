extends SceneTree
## Solver coverage: numbered deals are solved by R.solve within a 40000-step budget, and
## every solved line is replayed with R.can_move and R.apply to confirm it wins.
## A first run over deals 1..60 took 171.6 s (over the 170 s limit; 49 of the first 52
## solved, unsolved 8, 21, 35), so the test covers deals 1..40 and reports its runtime.
const R = preload("res://scripts/rules.gd")
const BUDGET := 40000
const DEALS := 40
const THRESHOLD := 37  # measured solved count for deals 1..40 (see report)
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var solved := 0
	var unsolved: Array = []
	for n in range(1, DEALS + 1):
		var st: Dictionary = R.deal(n)
		var path: Array = R.solve(st, BUDGET)
		if path.is_empty():
			unsolved.append(n)
			print("unsolved deal %d" % n)
			continue
		solved += 1
		var cur: Dictionary = st
		var ok := true
		for mv in path:
			if not R.can_move(cur, mv):
				ok = false
				break
			cur = R.apply(cur, mv)
		expect(ok, "deal %d: every step of the solver line is legal" % n)
		expect(R.won(cur), "deal %d: the replayed solver line wins" % n)
	var seconds := (Time.get_ticks_msec() - t0) / 1000.0
	print("unsolved deals: %s" % str(unsolved))
	print("solved %d of %d deals (threshold %d)" % [solved, DEALS, THRESHOLD])
	expect(solved >= THRESHOLD, "at least %d deals are solved (got %d)" % [THRESHOLD, solved])
	print("total runtime: %.1f s" % seconds)
	print("test_deals: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
