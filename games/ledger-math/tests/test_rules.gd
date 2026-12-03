extends SceneTree
## Rules gate: evaluation, equation structure, check(), and the generator over
## 150 seeds per difficulty (validity, uniqueness, tray, determinism and timing).
const R = preload("res://scripts/rules.gd")
const SEEDS := 150
const TOUGH_LIMIT_MS := 300.0
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_evaluate_cases()
	for d in R.SPECS.size():
		_generator_suite(d)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _evaluate_cases() -> void:
	expect(R.evaluate([2, 3, 4], ["+", "*"], 99) == 14, "standard order: 2 + 3 x 4 = 14")
	expect(R.evaluate([4, 2, 2], ["+", "*"], 20) == 8, "standard order: 4 + 2 x 2 = 8")
	expect(R.evaluate([10, 2, 3], ["-", "*"], 99) == 4, "10 - 2 x 3 = 4")
	expect(R.evaluate([20, 5, 2], ["/", "*"], 99) == 8, "20 / 5 x 2 = 8, left to right")
	expect(R.evaluate([12, 4, 2], ["/", "-"], 99) == 1, "12 / 4 - 2 = 1")
	expect(R.evaluate([2, 9, 4], ["+", "*"], 20) == -1, "intermediate product above the limit is invalid")
	expect(R.evaluate([2, 9, 4], ["+", "*"], 99) == 38, "same expression within the limit is 38")
	expect(R.evaluate([3, 5], ["-"], 99) == -1, "a negative result is invalid")
	expect(R.evaluate([5, 5], ["-"], 99) == -1, "zero is not a positive integer")
	expect(R.evaluate([7, 2], ["/"], 99) == -1, "inexact division is invalid")
	expect(R.evaluate([6, 3, 2], ["-", "/"], 99) == -1, "3 / 2 inside a term must be exact")
	expect(R.evaluate([15, 10], ["+"], 20) == -1, "result above the limit is invalid")
	expect(R.evaluate([15, 10, 5], ["+", "-"], 20) == -1, "running total above the limit is invalid")
	expect(R.evaluate([7, 0], ["+"], 99) == -1, "operands must be positive")
	expect(R.evaluate([1, 2], ["x"], 99) == -1, "unknown operator is invalid")
	expect(R.evaluate([1, 2], [], 99) == -1, "operand and operator counts must match")


func _generator_suite(d: int) -> void:
	var sp: Dictionary = R.SPECS[d]
	var n: int = sp["n"]
	var m := (n + 1) / 2
	var slowest_ms := 0.0
	var slowest_seed := -1
	var total_blanks := 0
	for seed_value in range(1, SEEDS + 1):
		var t0 := Time.get_ticks_usec()
		var p: Dictionary = R.generate(d, seed_value)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if ms > slowest_ms:
			slowest_ms = ms
			slowest_seed = seed_value
		var tag := "%s seed %d" % [sp["name"], seed_value]
		expect(not p.is_empty(), "%s generates" % tag)
		if p.is_empty():
			continue
		_check_puzzle(p, sp, tag)
		total_blanks += (p["blanks"] as Array).size()
		expect(JSON.stringify(R.generate(d, seed_value)) == JSON.stringify(p), "%s is deterministic" % tag)
	var sample: Dictionary = R.generate(d, 1)
	if not sample.is_empty():
		expect(R.equations(sample).size() == 2 * m, "%s has %d equations" % [sp["name"], 2 * m])
	print("%s: slowest %.1f ms (seed %d), mean blanks %.2f over %d seeds" % [
		sp["name"], slowest_ms, slowest_seed, float(total_blanks) / SEEDS, SEEDS])
	if d == 2:
		expect(slowest_ms < TOUGH_LIMIT_MS, "Tough generation under %d ms (slowest %.1f)" % [int(TOUGH_LIMIT_MS), slowest_ms])


func _check_puzzle(p: Dictionary, sp: Dictionary, tag: String) -> void:
	var n: int = sp["n"]
	var mx: int = sp["max"]
	expect(int(p["n"]) == n and int(p["max"]) == mx, "%s has the spec size and limit" % tag)
	var blanks: Array = p["blanks"]
	var want: int = sp["blanks"]
	expect(blanks.size() <= want and blanks.size() >= 1, "%s blank count %d within 1..%d" % [tag, blanks.size(), want])
	expect((p["tray"] as Array).size() == blanks.size(), "%s tray holds one tile per blank" % tag)
	var sol: Array = p["solution"]
	var blanked: Array = []
	for b in blanks:
		expect(int(p["cells"][b[0]][b[1]]) == 0, "%s blank starts empty" % tag)
		blanked.append(int(sol[b[0]][b[1]]))
	var tray: Array = []
	for v in p["tray"]:
		tray.append(int(v))
	blanked.sort()
	tray.sort()
	expect(blanked == tray, "%s tray is the multiset of blanked numbers" % tag)
	for r in range(0, n, 2):
		for c in range(0, n, 2):
			var v: int = sol[r][c]
			expect(v >= 1 and v <= mx, "%s value %d in range at %d,%d" % [tag, v, r, c])
			if not blanks.has([r, c]):
				expect(int(p["cells"][r][c]) == v, "%s given matches solution at %d,%d" % [tag, r, c])
	var eqs := R.equations(p)
	for e in eqs:
		var st := R.equation_state(p, sol, e)
		expect(st == "ok", "%s %s line %d balances in the solution" % [tag, e["axis"], e["line"]])
		for op in e["ops"]:
			expect(op in sp["ops"], "%s uses only allowed operators (%s)" % [tag, op])
	# The last row and the last column must both end on the shared bottom-right cell.
	var last_row: Dictionary = {}
	var last_col: Dictionary = {}
	for e in eqs:
		if e["line"] == n - 1:
			if e["axis"] == "row":
				last_row = e
			else:
				last_col = e
	expect(last_row["cells"].back() == [n - 1, n - 1] and last_col["cells"].back() == [n - 1, n - 1],
		"%s last row and last column share the bottom-right result" % tag)
	expect(int(sol[n - 1][n - 1]) >= 1, "%s bottom-right is a positive number" % tag)
	expect(R.count_solutions(p, 2) == 1, "%s has exactly one solution" % tag)
	var empty := _empty_grid(n)
	var none: Dictionary = R.check(p, empty)
	expect(not none["complete"] and not none["solved"], "%s empty board is incomplete" % tag)
	var full: Dictionary = R.check(p, sol)
	expect(full["complete"] and full["solved"] and (full["wrong_equations"] as Array).is_empty(), "%s solution checks solved" % tag)


func _empty_grid(n: int) -> Array:
	var g: Array = []
	for r in n:
		var row: Array = []
		row.resize(n)
		row.fill(0)
		g.append(row)
	return g
