extends RefCounted
## Exhaustive Killer Sudoku solver used to prove a puzzle has exactly one solution.
## Backtracking over bitmask candidates, picking the emptiest-choice cell each step.
## Cages are pruned with a memo of which digits can still complete (count, sum, used).

const R = preload("res://scripts/rules.gd")

static var _feas := PackedInt32Array()
static var _combos: Array = []

var cage_of := PackedInt32Array()
var cage_cells: Array = []
var rem_sum := PackedInt32Array()
var rem_cnt := PackedInt32Array()
var used := PackedInt32Array()
var grid := PackedInt32Array()
var cand := PackedInt32Array()
var queue: Array = []
var limit := 2
var budget := 200000
var nodes := 0
var found: Array = []
var aborted := false


## Digit sets (as masks) of `cnt` distinct digits adding to `total`.
static func combos(cnt: int, total: int) -> Array:
	if _combos.is_empty():
		for _c in 10:
			var row: Array = []
			for _s in 46:
				row.append([])
			_combos.append(row)
		for m in range(1, 512):
			var s := 0
			for d in range(1, 10):
				if m & (1 << (d - 1)):
					s += d
			_combos[R.pop(m)][s].append(m)
	return _combos[cnt][total]


## Digits that can still appear in a cage with `cnt` empty cells left, `total` still to add
## and `used_mask` digits already in it.
static func feasible(cnt: int, total: int, used_mask: int) -> int:
	if _feas.is_empty():
		_feas.resize(10 * 46 * 512)
		_feas.fill(-1)
	if cnt < 0 or cnt > 9 or total < 0 or total > 45:
		return 0
	var key := (cnt * 46 + total) * 512 + used_mask
	var v := _feas[key]
	if v >= 0:
		return v
	var out := 0
	for m in combos(cnt, total):
		if m & used_mask == 0:
			out |= m
	_feas[key] = out
	return out


## Intersection of every combination still possible: digits the cage must contain.
static func required(cnt: int, total: int, used_mask: int) -> int:
	var out := 511
	var any := false
	for m in combos(cnt, total):
		if m & used_mask == 0:
			out &= m
			any = true
	return out if any else 0


func setup(p: Dictionary, given: Array = []) -> bool:
	var cage: Array = p["cage"]
	cage_of = PackedInt32Array(cage)
	var n := (p["sums"] as Array).size()
	rem_sum.resize(n)
	rem_cnt.resize(n)
	used.resize(n)
	cage_cells = []
	for k in n:
		rem_sum[k] = int(p["sums"][k])
		rem_cnt[k] = 0
		used[k] = 0
		cage_cells.append([])
	for i in R.CELLS:
		rem_cnt[cage_of[i]] += 1
		cage_cells[cage_of[i]].append(i)
	grid.resize(R.CELLS)
	grid.fill(0)
	cand.resize(R.CELLS)
	cand.fill(511)
	found = []
	nodes = 0
	aborted = false
	queue = []
	# Initial cage restriction, then the given digits.
	for k in n:
		if not _restrict_cage(k):
			return false
	for i in given.size():
		if int(given[i]) != 0 and not _assign(i, int(given[i])):
			return false
	return _propagate()


## Re-applies the cage's feasible digits to its empty cells. False on a dead end.
func _restrict_cage(k: int) -> bool:
	if rem_cnt[k] == 0:
		return rem_sum[k] == 0
	var allow := feasible(rem_cnt[k], rem_sum[k], used[k])
	for c in cage_cells[k]:
		if grid[c] != 0:
			continue
		var m := cand[c] & allow
		if m == 0:
			return false
		if m != cand[c]:
			cand[c] = m
			if R.pop(m) == 1:
				queue.append(c)
	return true


func _assign(i: int, d: int) -> bool:
	var b := 1 << (d - 1)
	if grid[i] != 0:
		return grid[i] == d
	if not (cand[i] & b):
		return false
	grid[i] = d
	cand[i] = b
	for q in R.peers()[i]:
		if grid[q] == d:
			return false
		if grid[q] == 0 and cand[q] & b:
			var m: int = cand[q] & ~b
			if m == 0:
				return false
			cand[q] = m
			if R.pop(m) == 1:
				queue.append(q)
	var k := cage_of[i]
	used[k] |= b
	rem_sum[k] -= d
	rem_cnt[k] -= 1
	return _restrict_cage(k)


## Naked and hidden singles until nothing changes. False on a dead end.
func _propagate() -> bool:
	var us := R.units()
	while true:
		while not queue.is_empty():
			var c: int = queue.pop_back()
			if grid[c] != 0:
				continue
			var m: int = cand[c]
			if m == 0:
				return false
			if R.pop(m) == 1:
				if not _assign(c, R.digits_of(m)[0]):
					return false
		var changed := false
		for u in us:
			var seen := 0
			var twice := 0
			for c in u:
				var m: int = cand[c] if grid[c] == 0 else 0
				twice |= seen & m
				seen |= m
				if grid[c] != 0:
					seen |= 1 << (grid[c] - 1)
			if seen != 511:
				return false
			var once := seen & ~twice
			if once != 0:
				for c in u:
					if grid[c] == 0 and cand[c] & once:
						var only: int = cand[c] & once
						if R.pop(only) > 1:
							return false
						if cand[c] != only:
							cand[c] = only
							queue.append(c)
							changed = true
		if not changed and queue.is_empty():
			return true
	return true


## Finds up to `max_solutions` solutions of the puzzle (given digits optional). Returns the list.
func solve(p: Dictionary, given: Array = [], max_solutions: int = 2, node_budget: int = 200000) -> Array:
	limit = max_solutions
	budget = node_budget
	if setup(p, given):
		_search()
	return found


func _search() -> void:
	if aborted or found.size() >= limit:
		return
	nodes += 1
	if nodes > budget:
		aborted = true
		return
	var best := -1
	var best_n := 10
	for i in 81:
		if grid[i] != 0:
			continue
		var n := R.pop(cand[i])
		if n < best_n:
			best_n = n
			best = i
			if n == 2:
				break
	if best < 0:
		found.append(Array(grid))
		return
	var snap := [cand.duplicate(), grid.duplicate(), used.duplicate(), rem_sum.duplicate(), rem_cnt.duplicate()]
	for d in R.digits_of(cand[best]):
		queue = []
		if _assign(best, d) and _propagate():
			_search()
		cand = snap[0].duplicate()
		grid = snap[1].duplicate()
		used = snap[2].duplicate()
		rem_sum = snap[3].duplicate()
		rem_cnt = snap[4].duplicate()
		if aborted or found.size() >= limit:
			return
