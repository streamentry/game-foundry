extends SceneTree
## Hint gate: from an empty board, repeated reasoned hints solve every seed in at most
## one write per blank, each written value is the solution, and a planted wrong number
## is returned before anything new is written. Step kinds are printed as evidence.
const R = preload("res://scripts/rules.gd")
const H = preload("res://scripts/hints.gd")
const SEEDS := 60
const TOUGH_SEEDS := 30
var checks := 0
var failures := 0
var kind_totals := {}


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for d in R.SPECS.size():
		_suite(d, SEEDS if d < 2 else TOUGH_SEEDS)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _suite(d: int, seeds: int) -> void:
	var counts := {"line": 0, "answer": 0, "fix": 0}
	var solved_seeds := 0
	var planted_seeds := 0
	for seed_value in range(1, seeds + 1):
		var p: Dictionary = R.generate(d, seed_value)
		var tag := "d%d seed %d" % [d, seed_value]
		expect(not p.is_empty(), "%s generates" % tag)
		if p.is_empty():
			continue
		var blanks: Array = p["blanks"]
		var assign := _empty_assign(blanks.size())
		var writes := _run_to_end(p, assign, counts, tag)
		expect(writes <= blanks.size(), "%s writes %d <= blanks %d" % [tag, writes, blanks.size()])
		var solved: bool = R.check(p, _placed(p, assign))["solved"]
		expect(solved, "%s is solved by the hints" % tag)
		if solved:
			solved_seeds += 1
		# Plant two wrong numbers on the solved board, then hints must return them first.
		if _plant_wrong(p, assign):
			planted_seeds += 1
			_check_planted(p, assign, tag, counts)
	var line := "hints d%d: line=%d answer=%d fix=%d (%d seeds, %d solved, %d planted)" % [
		d, counts["line"], counts["answer"], counts["fix"], seeds, solved_seeds, planted_seeds]
	print(line)
	expect(solved_seeds == seeds, "d%d: every seed solved by hints" % d)
	for k in counts:
		kind_totals[k] = int(kind_totals.get(k, 0)) + int(counts[k])


## Applies steps from an empty board until the hint has nothing to add. Returns the
## number of writes (not fixes). Fails the test if any written value is not the solution.
func _run_to_end(p: Dictionary, assign: Array, counts: Dictionary, tag: String) -> int:
	var blanks: Array = p["blanks"]
	var sol: Array = p["solution"]
	var writes := 0
	var guard := blanks.size() * 4 + 8
	while guard > 0:
		guard -= 1
		var step: Dictionary = H.next_step(p, assign)
		if step.is_empty():
			break
		_check_reason(step, tag)
		counts[step["kind"]] = int(counts[step["kind"]]) + 1
		var b: int = step["blank"]
		var cell: Array = blanks[b]
		if step["kind"] == "fix":
			expect(int(assign[b]) >= 0, "%s fix returns a written tile" % tag)
			assign[b] = -1
			continue
		expect(int(step["tile"]) >= 0 and int(assign[b]) < 0, "%s writes into an empty blank" % tag)
		expect(int(p["tray"][step["tile"]]) == int(sol[cell[0]][cell[1]]), "%s %s writes the solution value" % [tag, step["kind"]])
		assign[b] = int(step["tile"])
		writes += 1
	expect(guard > 0, "%s hint loop ends" % tag)
	return writes


## Two blanks with different tray values swap tiles: both are wrong and must come back.
func _plant_wrong(p: Dictionary, assign: Array) -> bool:
	var blanks: Array = p["blanks"]
	var sol: Array = p["solution"]
	for i in blanks.size():
		for j in range(i + 1, blanks.size()):
			var ci: Array = blanks[i]
			var cj: Array = blanks[j]
			if int(sol[ci[0]][ci[1]]) != int(sol[cj[0]][cj[1]]):
				var t := int(assign[i])
				assign[i] = int(assign[j])
				assign[j] = t
				return true
	return false


func _check_planted(p: Dictionary, assign: Array, tag: String, counts: Dictionary) -> void:
	var blanks: Array = p["blanks"]
	var sol: Array = p["solution"]
	var first_wrong := -1
	for b in blanks.size():
		var cell: Array = blanks[b]
		if int(assign[b]) >= 0 and int(p["tray"][assign[b]]) != int(sol[cell[0]][cell[1]]):
			first_wrong = b
			break
	var step: Dictionary = H.next_step(p, assign)
	expect(step.get("kind", "") == "fix", "%s planted wrong number is returned first" % tag)
	expect(int(step.get("blank", -2)) == first_wrong, "%s fix targets the lowest wrong blank" % tag)
	_check_reason(step, tag)
	_run_to_end(p, assign, counts, tag + " planted")
	expect(R.check(p, _placed(p, assign))["solved"], "%s planted page solves" % tag)


func _check_reason(step: Dictionary, tag: String) -> void:
	var reason: String = step.get("reason", "")
	expect(reason.length() > 0, "%s reason is not empty" % tag)
	expect(not reason.contains("!"), "%s reason has no exclamation mark" % tag)


func _empty_assign(n: int) -> Array:
	var a: Array = []
	for i in n:
		a.append(-1)
	return a


func _placed(p: Dictionary, assign: Array) -> Array:
	var grid: Array = (p["cells"] as Array).duplicate(true)
	for b in assign.size():
		if int(assign[b]) >= 0:
			var cell: Array = p["blanks"][b]
			grid[cell[0]][cell[1]] = int(p["tray"][assign[b]])
	return grid
