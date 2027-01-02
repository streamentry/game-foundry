extends SceneTree
# Solver: unique answer, several answers, contradictions, and a separate brute-force counter as an oracle.

const Grid := preload("res://scripts/suguru/grid.gd")
const Solver := preload("res://scripts/suguru/solver.gd")

var _checks := 0
var _failures := 0
var _brute_found := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)


func _fixture() -> Dictionary:
	return {
		"w": 3,
		"h": 3,
		"regions": [0, 0, 0, 0, 0, 1, 1, 1, 1],
		"givens": [2, 4, 0, 0, 0, 2, 1, 0, 0],
		"solution": [2, 4, 1, 3, 5, 2, 1, 4, 3],
	}


func _fixture_b() -> Dictionary:
	# 4x3 board with three regions (sizes 2, 5, 5) and three givens.
	return {
		"w": 4,
		"h": 3,
		"regions": [2, 2, 0, 0, 1, 0, 0, 0, 1, 1, 1, 1],
		"givens": [1, 0, 5, 0, 0, 0, 0, 0, 0, 0, 3, 0],
		"solution": [1, 2, 5, 3, 5, 4, 1, 2, 1, 2, 3, 4],
	}


func _with_givens(base: Dictionary, givens: Array) -> Dictionary:
	var copy := base.duplicate()
	copy["givens"] = givens
	return copy


# Independent oracle: plain depth-first count over cells in index order, no propagation.
func _brute_legal(i: int, v: int, w: int, regions: Array, values: Array, sizes: Dictionary) -> bool:
	if v < 1 or v > int(sizes[regions[i]]):
		return false
	for j in range(values.size()):
		if j == i or int(values[j]) != v:
			continue
		if regions[j] == regions[i]:
			return false
		var dx: int = absi((j % w) - (i % w))
		var dy: int = absi(int(j / w) - int(i / w))
		if dx <= 1 and dy <= 1:
			return false
	return true


func _brute_walk(i: int, w: int, h: int, regions: Array, givens: Array, sizes: Dictionary, values: Array, limit: int) -> void:
	if _brute_found >= limit:
		return
	if i == w * h:
		_brute_found += 1
		return
	if int(givens[i]) != 0:
		if _brute_legal(i, int(givens[i]), w, regions, values, sizes):
			_brute_walk(i + 1, w, h, regions, givens, sizes, values, limit)
		return
	for v in range(1, int(sizes[regions[i]]) + 1):
		if _brute_legal(i, v, w, regions, values, sizes):
			values[i] = v
			_brute_walk(i + 1, w, h, regions, givens, sizes, values, limit)
			values[i] = 0
			if _brute_found >= limit:
				return


func _brute_count(puzzle: Dictionary, limit: int) -> int:
	var regions: Array = puzzle["regions"]
	var givens: Array = puzzle["givens"]
	var sizes := {}
	for r in regions:
		sizes[r] = int(sizes.get(r, 0)) + 1
	var values: Array = givens.duplicate()
	_brute_found = 0
	_brute_walk(0, int(puzzle["w"]), int(puzzle["h"]), regions, givens, sizes, values, limit)
	return _brute_found


func _init() -> void:
	var puzzle := _fixture()
	var unique := Solver.count_solutions(puzzle, 2)
	_check(int(unique["count"]) == 1, "the fixture has exactly one solution")
	_check(unique["solution"] == puzzle["solution"], "the solver returns the stored solution")

	var loose := _with_givens(puzzle, [0, 4, 0, 0, 0, 2, 1, 0, 0])
	var several := Solver.count_solutions(loose, 3)
	_check(int(several["count"]) >= 2, "removing a given gives at least two solutions")

	var contradiction := _with_givens(puzzle, [2, 4, 2, 0, 0, 2, 1, 0, 0])
	var none := Solver.count_solutions(contradiction, 2)
	_check(int(none["count"]) == 0, "two equal touching givens give no solution")
	_check((none["solution"] as Array).is_empty(), "no solution is returned when there is none")

	# Differential check: the solver must agree with the brute-force oracle on every subset of givens.
	var mismatches := 0
	var checked := 0
	for base in [_fixture(), _fixture_b()]:
		var all_givens: Array = base["givens"]
		var positions: Array = []
		for i in range(all_givens.size()):
			if int(all_givens[i]) != 0:
				positions.append(i)
		for mask in range(1 << positions.size()):
			var givens: Array = []
			givens.resize(all_givens.size())
			givens.fill(0)
			for k in range(positions.size()):
				if mask & (1 << k):
					givens[positions[k]] = all_givens[positions[k]]
			var candidate := _with_givens(base, givens)
			var fast := int(Solver.count_solutions(candidate, 3)["count"])
			var slow := _brute_count(candidate, 3)
			checked += 1
			if fast != slow:
				mismatches += 1
				printerr("MISMATCH mask %d: solver %d, brute %d" % [mask, fast, slow])
			if fast >= 1:
				var answer: Array = Solver.count_solutions(candidate, 1)["solution"]
				_check(Grid.check_values(candidate, answer).is_empty(), "a returned solution follows every rule")
				_check(Grid.is_complete(candidate, answer), "a returned solution is complete")
	_check(checked == 24, "all subsets of givens were compared (16 + 8)")
	_check(mismatches == 0, "solver agrees with the brute-force oracle on every subset")

	print("test_solver: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
