extends SceneTree
## Checks the baked journey as shipped (J.COUNT boards, 60 today):
##  (a) the journey holds exactly J.COUNT baked boards;
##  (b) every board is valid, has exactly one solution and that solution is the stored one;
##  (c) the human logic solver (logic.gd, all tiers) alone finishes every board to its solution;
##  (d) boards 37..60 are exactly what the runtime deals: G.generate(9000 + n, diff_of(n), 0.5);
##  (e) no two boards share a cage layout or a solution grid under the 8 symmetries of the square
##      (solution grids also up to digit relabelling).
## Run: Godot --headless --path games/killer-sudoku-table --script res://tests/test_levels.gd
const R = preload("res://scripts/rules.gd")
const S = preload("res://scripts/solver.gd")
const L = preload("res://scripts/logic.gd")
const G = preload("res://scripts/generator.gd")
const J = preload("res://scripts/journey.gd")
const FIRST_DEALT := 37
var checks := 0
var failures := 0


func report(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + message)
	else:
		failures += 1
		print("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(540.0)
	watchdog.timeout.connect(func() -> void:
		print("FAIL: levels watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	var list := J.baked()
	report(list.size() == 60 and list.size() == J.COUNT, "the journey holds %d baked boards (J.COUNT %d)" % [list.size(), J.COUNT])
	_valid_and_unique(list)
	_logic_alone(list)
	_dealt_boards(list)
	_no_duplicates(list)
	print("test_levels: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _valid_and_unique(list: Array) -> void:
	var invalid: Array = []
	var not_unique: Array = []
	var wrong: Array = []
	for i in list.size():
		var p: Dictionary = list[i]
		if not R.valid_puzzle(p):
			invalid.append(i + 1)
			continue
		var solver := S.new()
		var found := solver.solve(p, [], 2, 400000)
		if found.size() != 1 or solver.aborted:
			not_unique.append(i + 1)
		elif found[0] != p["solution"]:
			wrong.append(i + 1)
	report(invalid.is_empty(), "every board is valid (invalid: %s)" % str(invalid))
	report(not_unique.is_empty(), "every board has exactly one solution (not unique: %s)" % str(not_unique))
	report(wrong.is_empty(), "every unique solution equals the stored solution (mismatch: %s)" % str(wrong))


func _logic_alone(list: Array) -> void:
	var stalled: Array = []
	var wrong: Array = []
	for i in list.size():
		var p: Dictionary = list[i]
		var vals: Array = []
		vals.resize(R.CELLS)
		vals.fill(0)
		var ok := true
		for _step in R.CELLS:
			var s := L.step(p, vals, 2)
			if s.is_empty():
				ok = false
				break
			if int(s["digit"]) != int(p["solution"][s["cell"]]) or int(vals[s["cell"]]) != 0:
				wrong.append(i + 1)
				ok = false
				break
			vals[s["cell"]] = s["digit"]
		if ok and not (R.is_solved(p, vals) and vals == p["solution"]):
			wrong.append(i + 1)
		elif not ok and not wrong.has(i + 1):
			stalled.append(i + 1)
	report(stalled.is_empty(), "logic alone finishes every board (stalled: %s)" % str(stalled))
	report(wrong.is_empty(), "every logic step matches the solution (wrong: %s)" % str(wrong))


func _dealt_boards(list: Array) -> void:
	var differ: Array = []
	for n in range(FIRST_DEALT, list.size() + 1):
		var g := G.generate(9000 + n, J.diff_of(n), 0.5)
		var p: Dictionary = list[n - 1]
		if g.is_empty() or p["cage"] != g["cage"] or p["sums"] != g["sums"] or p["solution"] != g["solution"] or p["seed"] != 9000 + n:
			differ.append(n)
	report(differ.is_empty(), "boards %d..%d equal the runtime deal G.generate(9000 + n, diff_of(n), 0.5) (differ: %s)" % [FIRST_DEALT, list.size(), str(differ)])


## The eight symmetries of the square as cell maps: identity, three rotations, four reflections.
static func _sym(t: int, i: int) -> int:
	var r := i / 9
	var c := i % 9
	var r2 := r
	var c2 := c
	match t:
		0: r2 = r; c2 = c
		1: r2 = c; c2 = 8 - r
		2: r2 = 8 - r; c2 = 8 - c
		3: r2 = 8 - c; c2 = r
		4: r2 = r; c2 = 8 - c
		5: r2 = 8 - r; c2 = c
		6: r2 = c; c2 = r
		7: r2 = 8 - c; c2 = 8 - r
	return r2 * 9 + c2


## Canonical key of a cage layout with sums: cage ids relabelled in first-appearance order
## after each symmetry, each cell written as its cage id and cage sum; smallest over the 8.
static func partition_key(p: Dictionary) -> String:
	var cage: Array = p["cage"]
	var sums: Array = p["sums"]
	var best := ""
	for t in 8:
		var label_at: Array = []
		var sum_at: Array = []
		label_at.resize(R.CELLS)
		sum_at.resize(R.CELLS)
		for i in R.CELLS:
			var j := _sym(t, i)
			label_at[j] = int(cage[i])
			sum_at[j] = int(sums[int(cage[i])])
		var map := {}
		var parts: Array = []
		for j in R.CELLS:
			var c: int = label_at[j]
			if not map.has(c):
				var next: int = map.size()
				map[c] = next
			parts.append("%d:%d" % [int(map[c]), int(sum_at[j])])
		var key := ",".join(parts)
		if best == "" or key < best:
			best = key
	return best


## Canonical key of a solution grid under the 8 symmetries and digit relabelling.
static func grid_key(sol: Array) -> String:
	var best := ""
	for t in 8:
		var at: Array = []
		at.resize(R.CELLS)
		for i in R.CELLS:
			at[_sym(t, i)] = int(sol[i])
		var map := {}
		var parts: Array = []
		for j in R.CELLS:
			var d: int = at[j]
			if not map.has(d):
				var next: int = map.size()
				map[d] = next
			parts.append(str(int(map[d])))
		var key := "".join(parts)
		if best == "" or key < best:
			best = key
	return best


func _no_duplicates(list: Array) -> void:
	var layouts := {}
	var grids := {}
	var dup_layouts: Array = []
	var dup_grids: Array = []
	for i in list.size():
		var n := i + 1
		var pk := partition_key(list[i])
		if layouts.has(pk):
			dup_layouts.append("%d=%d" % [n, int(layouts[pk])])
		else:
			layouts[pk] = n
		var gk := grid_key(list[i]["solution"])
		if grids.has(gk):
			dup_grids.append("%d=%d" % [n, int(grids[gk])])
		else:
			grids[gk] = n
	report(dup_layouts.is_empty(), "no two boards share a cage layout under the 8 symmetries (duplicates: %s)" % str(dup_layouts))
	report(dup_grids.is_empty(), "no two solution grids match under the 8 symmetries and digit relabelling (duplicates: %s)" % str(dup_grids))
