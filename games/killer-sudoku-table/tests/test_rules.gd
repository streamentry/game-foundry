extends SceneTree
## Pure rules, solver, generator and hint logic (no scene):
##  - rule helpers and puzzle validation reject broken boards;
##  - the solver finds a second solution when one exists and proves uniqueness when it does not;
##  - every baked journey board (J.COUNT) is valid, has exactly one solution, falls to logic alone,
##    respects its difficulty's limits; boards 1..J.TIERED get harder within their tier (boards past
##    them alternate Medium and Hard as the runtime deals them, so they are not sorted);
##  - the seeded generator, over many seeds and all three difficulties, returns valid,
##    deterministic, uniquely solvable boards that logic alone can finish;
##  - hints are sound: from empty and from random partial correct fills, every deduction names the
##    solution's digit with a short sentence.
const R = preload("res://scripts/rules.gd")
const S = preload("res://scripts/solver.gd")
const L = preload("res://scripts/logic.gd")
const G = preload("res://scripts/generator.gd")
const J = preload("res://scripts/journey.gd")
const SEEDS_PER_DIFF := 30
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(540.0)
	watchdog.timeout.connect(func() -> void:
		push_error("rules watchdog")
		quit(1))
	call_deferred("_run")


func _unique(p: Dictionary) -> bool:
	var solver := S.new()
	var found := solver.solve(p, [], 2, 400000)
	return found.size() == 1 and not solver.aborted and found[0] == p["solution"]


func _run() -> void:
	_helpers()
	_solver()
	_journey()
	_generator()
	_hints()
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _helpers() -> void:
	expect(R.units().size() == 27 and (R.units()[20] as Array).size() == 9, "27 units of nine cells")
	expect((R.peers()[0] as PackedInt32Array).size() == 20 and (R.peers()[40] as PackedInt32Array).size() == 20, "every cell has 20 peers")
	expect(R.box(0) == 0 and R.box(80) == 8 and R.box(31) == 4, "box numbering")
	expect(S.combos(2, 3).size() == 1 and S.combos(2, 17).size() == 1 and S.combos(3, 6).size() == 1, "known cage combinations")
	expect(S.feasible(2, 3, 0) == 3 and S.feasible(2, 3, 1) == 0, "feasible digits shrink with used digits")
	expect(R.digits_of(S.required(2, 3, 0)) == [1, 2], "a pair totalling 3 must hold 1 and 2")
	var p := J.puzzle(1)
	expect(R.valid_puzzle(p), "board 1 validates")
	var bad := p.duplicate(true)
	bad["sums"][0] = int(bad["sums"][0]) + 1
	expect(not R.valid_puzzle(bad), "a wrong cage sum is rejected")
	bad = p.duplicate(true)
	bad["solution"][0] = int(bad["solution"][1])
	expect(not R.valid_puzzle(bad), "a solution that repeats a digit is rejected")
	expect(not R.valid_puzzle({}) and not R.valid_puzzle(null) and not R.valid_puzzle({"cage": [1], "sums": [], "solution": []}), "junk is rejected")
	var vals: Array = p["solution"].duplicate()
	expect(R.is_solved(p, vals) and R.conflicts(p, vals).is_empty() and R.mistakes(p, vals).is_empty(), "the solution has no conflicts or mistakes")
	vals[0] = 1 + int(vals[0]) % 9
	expect(R.mistakes(p, vals) == [0] and 0 in R.conflicts(p, vals), "a changed digit is a mistake and a conflict")
	vals[0] = 0
	expect(not R.is_full(vals) and not R.is_solved(p, vals), "an empty square means not solved")


func _cage_ok(p: Dictionary, grid: Array) -> bool:
	var cells := R.cage_cells(p)
	for k in cells.size():
		var total := 0
		var seen := 0
		for c in cells[k]:
			total += int(grid[c])
			seen |= 1 << (int(grid[c]) - 1)
		if total != int(p["sums"][k]) or R.pop(seen) != (cells[k] as Array).size():
			return false
	return true


## Merging neighbouring cages throws information away, so some merged boards gain a second
## solution. The solver must find it, and every grid it reports must obey every rule.
func _merged(p: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var groups := R.cage_cells(p)
	var sol: Array = p["solution"]
	for _try in 40:
		var a: int = rng.randi_range(0, groups.size() - 1)
		var near: Array = []
		for c in groups[a]:
			for n in R.neighbours(c):
				for k in groups.size():
					if k != a and (groups[k] as Array).has(n) and not near.has(k):
						near.append(k)
		if near.is_empty():
			continue
		var b: int = near[rng.randi_range(0, near.size() - 1)]
		var seen := 0
		var clash := false
		for c in groups[a] + groups[b]:
			if seen & (1 << (int(sol[c]) - 1)):
				clash = true
			seen |= 1 << (int(sol[c]) - 1)
		if clash:
			continue
		var merged: Array = groups[a] + groups[b]
		var out: Array = []
		for k in groups.size():
			if k != a and k != b:
				out.append(groups[k])
		out.append(merged)
		groups = out
		if groups.size() < 12:
			break
		var q := G._puzzle(sol, groups)
		var solver := S.new()
		var found := solver.solve(q, [], 2, 60000)
		if found.size() == 2 and not solver.aborted:
			for g in found:
				expect(R.valid_grid(g) and _cage_ok(q, g), "a solution the solver reports obeys every rule")
			expect(found[0] != found[1], "the two reported solutions differ")
			return q
	return {}


func _solver() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var hits := 0
	for n in [3, 8, 15, 20, 27]:
		var q := _merged(J.puzzle(n), rng)
		if not q.is_empty():
			hits += 1
	expect(hits >= 1, "the solver finds second solutions when information is thrown away (%d of 5 boards)" % hits)
	# Given digits narrow it down: with the whole solution given there is exactly one.
	var p := J.puzzle(10)
	var full := S.new().solve(p, p["solution"], 2, 1000)
	expect(full.size() == 1 and full[0] == p["solution"], "with every digit given the solution is unique")
	# A contradiction is reported as no solution.
	var broken: Array = (p["solution"] as Array).duplicate()
	broken[0] = 1 + int(broken[0]) % 9
	expect(S.new().solve(p, broken, 2, 1000).is_empty(), "a wrong given has no solution")


func _journey() -> void:
	var list := J.baked()
	expect(list.size() == J.COUNT and J.COUNT >= 30, "the journey has %d built-in boards" % list.size())
	var seen := {}
	var last_hard := {0: -999.0, 1: -999.0, 2: -999.0}
	for i in mini(list.size(), J.TIERED):
		var p: Dictionary = list[i]
		var n := i + 1
		var d: int = p["diff"]
		expect(R.valid_puzzle(p), "board %d is valid" % n)
		expect(d == J.diff_of(n), "board %d belongs to %s" % [n, J.diff_name(n)])
		expect(_unique(p), "board %d has exactly one solution" % n)
		expect(L.solvable(p, 1), "board %d falls to logic alone" % n)
		expect(R.singletons(p) <= G.MAX_GIVENS[d] and R.cage_count(p) <= G.MAX_CAGES[d], "board %d respects its limits (%d cages, %d single squares)" % [n, R.cage_count(p), R.singletons(p)])
		expect(R.max_cage(p) <= d + 3, "board %d cage sizes fit %s" % [n, R.DIFFS[d]])
		var key := str(p["solution"])
		expect(not seen.has(key), "board %d is not a repeat" % n)
		seen[key] = true
		var h := G.hardness(p)
		expect(h >= float(last_hard[d]) - 0.001, "board %d is no easier than the one before it in %s (%.1f vs %.1f)" % [n, R.DIFFS[d], h, last_hard[d]])
		last_hard[d] = h
	# Tiers get harder on average.
	var avg := [0.0, 0.0, 0.0]
	for i in mini(list.size(), J.TIERED):
		avg[list[i]["diff"]] += G.hardness(list[i]) / float(J.PER_TIER)
	expect(avg[0] < avg[1] and avg[1] < avg[2], "average hardness rises Easy %.1f < Medium %.1f < Hard %.1f" % [avg[0], avg[1], avg[2]])
	expect(R.valid_puzzle(J.puzzle(37)) and R.valid_puzzle(J.puzzle(50)), "boards past the journey are dealt")


func _generator() -> void:
	var total_ms := 0
	for diff in 3:
		var ok := 0
		var givens := 0
		for k in SEEDS_PER_DIFF:
			var seed_no := 5000 + diff * 100 + k
			var t0 := Time.get_ticks_msec()
			var p := G.generate(seed_no, diff, float(k) / float(SEEDS_PER_DIFF - 1))
			total_ms += Time.get_ticks_msec() - t0
			expect(not p.is_empty(), "seed %d (%s) produced a board" % [seed_no, R.DIFFS[diff]])
			if p.is_empty():
				continue
			ok += 1
			givens += R.singletons(p)
			expect(R.valid_puzzle(p), "seed %d: valid board" % seed_no)
			expect(_unique(p), "seed %d (%s): exactly one solution" % [seed_no, R.DIFFS[diff]])
			expect(L.solvable(p, 1), "seed %d: logic alone finishes it" % seed_no)
			expect(R.singletons(p) <= G.MAX_GIVENS[diff] and R.max_cage(p) <= diff + 3, "seed %d: within the %s limits" % [seed_no, R.DIFFS[diff]])
			if k < 3:
				var q := G.generate(seed_no, diff, float(k) / float(SEEDS_PER_DIFF - 1))
				expect(q["cage"] == p["cage"] and q["solution"] == p["solution"], "seed %d is deterministic" % seed_no)
		print("%s: %d/%d boards, %.1f single squares on average" % [R.DIFFS[diff], ok, SEEDS_PER_DIFF, float(givens) / maxf(1.0, ok)])
	print("generator: %d ms in all" % total_ms)


func _step_ok(p: Dictionary, vals: Array, label: String) -> void:
	var s := L.step(p, vals, 2)
	expect(not s.is_empty(), "%s: a deduction exists" % label)
	if s.is_empty():
		return
	expect(int(s["digit"]) == int(p["solution"][s["cell"]]), "%s: the deduction is the solution digit (%s)" % [label, s["kind"]])
	expect(int(vals[s["cell"]]) == 0, "%s: it targets an empty square" % label)
	var words := (s["text"] as String).split(" ", false).size()
	expect(words >= 6 and words <= 26 and (s["text"] as String).ends_with("."), "%s: one plain sentence (%d words): %s" % [label, words, s["text"]])


func _hints() -> void:
	var kinds := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for n in [1, 5, 12, 13, 20, 24, 25, 30, 36]:
		var p := J.puzzle(n)
		# Soundness from empty all the way to a full board.
		var vals: Array = []
		vals.resize(81)
		vals.fill(0)
		var ok := true
		for _i in 81:
			var s := L.step(p, vals, 2)
			if s.is_empty() or int(s["digit"]) != int(p["solution"][s["cell"]]):
				ok = false
				break
			kinds[s["kind"]] = int(kinds.get(s["kind"], 0)) + 1
			vals[s["cell"]] = s["digit"]
		expect(ok and R.is_solved(p, vals), "board %d: hints lead from empty to solved" % n)
		# Soundness from random partial correct fills.
		for trial in 4:
			var part: Array = []
			part.resize(81)
			part.fill(0)
			for c in 81:
				if rng.randf() < 0.2 + 0.15 * trial:
					part[c] = p["solution"][c]
			if R.is_full(part):
				continue
			_step_ok(p, part, "board %d partial %d" % [n, trial])
	print("hint kinds used: %s" % str(kinds))
	expect(kinds.has("cage_sum") and kinds.has("naked_cage") and kinds.has("hidden"), "the hints use cage sums, cage combinations and sudoku rules")
	# Texts mention what they use.
	var p1 := J.puzzle(1)
	var empty: Array = []
	empty.resize(81)
	empty.fill(0)
	var first := L.step(p1, empty, 2)
	expect(first["kind"] == "cage_sum" and (first["text"] as String).contains("single square"), "the first hint on board 1 is a lone-square cage: %s" % first["text"])
	# A cage of several squares with one left open explains itself with its total.
	var two := J.puzzle(13)
	var part: Array = two["solution"].duplicate()
	var cells := R.cage_cells(two)
	var shown := ""
	for k in cells.size():
		if (cells[k] as Array).size() >= 2:
			part[cells[k][0]] = 0
			var s2 := L.step(two, part, 0)
			if not s2.is_empty() and s2["kind"] == "cage_sum":
				shown = s2["text"]
			break
	expect(shown.contains("cage totals") and shown.contains("so this cell is"), "a cage with one open square says its total: %s" % shown)
