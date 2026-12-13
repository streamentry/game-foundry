extends RefCounted
## Seeded Killer Sudoku generator. Same (seed, difficulty, ramp) always gives the same board.
## 1. a random complete grid, 2. random cages with sizes drawn from the difficulty's mix,
## 3. repair: while the exhaustive solver finds a second solution, split a cage that touches
## the cells where the two solutions differ, 4. accept only boards whose cage mix, given-digit
## count and logic grade (see logic.gd) fit the difficulty, so hints never run dry.

const R = preload("res://scripts/rules.gd")
const S = preload("res://scripts/solver.gd")
const L = preload("res://scripts/logic.gd")

const ATTEMPTS := 60
const SOLVE_BUDGET := 30000
const SCORE_CAP := 24
const ROUNDS := 1500
const GIVEN_COST := 0.1
## Cage-size mix per difficulty at ramp 0 and ramp 1: weights for sizes 1..5.
const MIX := [
	[[0.05, 0.50, 0.35, 0.10, 0.0], [0.03, 0.35, 0.40, 0.22, 0.0]],
	[[0.03, 0.30, 0.37, 0.25, 0.05], [0.02, 0.20, 0.33, 0.33, 0.12]],
	[[0.02, 0.15, 0.33, 0.30, 0.20], [0.01, 0.08, 0.25, 0.34, 0.32]],
]
const MAX_GIVENS := [14, 8, 6]
## Most cages (so fewest cells per cage on average) and the allowed share of hidden-single steps.
const MAX_CAGES := [42, 36, 33]
const MIN_HIDDEN := [0, 6, 14]
const MAX_HIDDEN := [14, 30, 60]


static func generate(seed_no: int, diff: int, ramp: float = 0.5) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no * 1009 + diff * 7919 + 13
	diff = clampi(diff, 0, 2)
	for attempt in ATTEMPTS:
		var sol := random_grid(rng)
		var groups := _initial_cages(rng, sol, diff, ramp)
		var p := _repair(rng, sol, groups, diff, ramp)
		if p.is_empty():
			continue
		p["diff"] = diff
		p["seed"] = seed_no
		if not _accept(p, diff):
			continue
		p["attempts"] = attempt + 1
		return p
	return {}


static func _accept(p: Dictionary, diff: int) -> bool:
	if R.singletons(p) > MAX_GIVENS[diff] or R.cage_count(p) > MAX_CAGES[diff]:
		return false
	if R.max_cage(p) > diff + 3:
		return false
	var prof := L.profile(p)
	return not prof.is_empty() and prof[1] >= MIN_HIDDEN[diff] and prof[1] <= MAX_HIDDEN[diff]


## How hard a board feels, for ordering the journey: fewer, larger cages, fewer given digits
## and more hidden-single / cage-combination steps all raise it.
static func hardness(p: Dictionary) -> float:
	var prof := L.profile(p)
	var hidden: int = prof[1] + prof[2] * 2 if not prof.is_empty() else 40
	return (45.0 - R.cage_count(p)) * 2.0 + hidden - R.singletons(p) * 1.5


## A random complete valid grid.
static func random_grid(rng: RandomNumberGenerator) -> Array:
	var grid := PackedInt32Array()
	grid.resize(81)
	grid.fill(0)
	var masks := {"r": PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0]), "c": PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0]),
		"b": PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])}
	_fill(rng, grid, masks, 0)
	return Array(grid)


static func _fill(rng: RandomNumberGenerator, grid: PackedInt32Array, masks: Dictionary, i: int) -> bool:
	if i == 81:
		return true
	var rm: PackedInt32Array = masks["r"]
	var cm: PackedInt32Array = masks["c"]
	var bm: PackedInt32Array = masks["b"]
	var r := i / 9
	var c := i % 9
	var b := R.box(i)
	var options := R.digits_of(~(rm[r] | cm[c] | bm[b]) & 511)
	# Fisher-Yates with the seeded rng.
	for j in range(options.size() - 1, 0, -1):
		var k := rng.randi_range(0, j)
		var t = options[j]
		options[j] = options[k]
		options[k] = t
	for d in options:
		var bit: int = 1 << (int(d) - 1)
		grid[i] = d
		rm[r] |= bit
		cm[c] |= bit
		bm[b] |= bit
		if _fill(rng, grid, masks, i + 1):
			return true
		rm[r] &= ~bit
		cm[c] &= ~bit
		bm[b] &= ~bit
	grid[i] = 0
	return false


static func _pick_size(rng: RandomNumberGenerator, diff: int, ramp: float) -> int:
	var a: Array = MIX[diff][0]
	var b: Array = MIX[diff][1]
	var roll := rng.randf()
	var acc := 0.0
	for s in 5:
		acc += lerpf(a[s], b[s], ramp)
		if roll <= acc:
			return s + 1
	return 2


static func _initial_cages(rng: RandomNumberGenerator, sol: Array, diff: int, ramp: float) -> Array:
	return _grow(rng, sol, range(81), diff, ramp)


## Random connected cages (distinct digits) covering exactly the cells in `pool`.
static func _grow(rng: RandomNumberGenerator, sol: Array, pool: Array, diff: int, ramp: float) -> Array:
	var open := {}
	for c in pool:
		open[c] = true
	var order: Array = pool.duplicate()
	for j in range(order.size() - 1, 0, -1):
		var k := rng.randi_range(0, j)
		var t = order[j]
		order[j] = order[k]
		order[k] = t
	var groups: Array = []
	for start in order:
		if not open.has(start):
			continue
		open.erase(start)
		var target := _pick_size(rng, diff, ramp)
		var cells: Array = [start]
		var seen: int = 1 << (int(sol[start]) - 1)
		while cells.size() < target:
			var frontier: Array = []
			for c in cells:
				for n in R.neighbours(c):
					if open.has(n) and not (seen & (1 << (int(sol[n]) - 1))) and not frontier.has(n):
						frontier.append(n)
			if frontier.is_empty():
				break
			var pick: int = frontier[rng.randi_range(0, frontier.size() - 1)]
			cells.append(pick)
			open.erase(pick)
			seen |= 1 << (int(sol[pick]) - 1)
		groups.append(cells)
	return _absorb(rng, sol, groups, diff)


## Folds each single cell into a neighbouring cage with room and a different digit.
static func _absorb(rng: RandomNumberGenerator, sol: Array, groups: Array, diff: int) -> Array:
	var cap: int = diff + 3
	var owner := {}
	for k in groups.size():
		for c in groups[k]:
			owner[c] = groups[k]
	for g in groups.duplicate():
		if (g as Array).size() != 1:
			continue
		var c: int = g[0]
		var options: Array = []
		for n in R.neighbours(c):
			if not owner.has(n):
				continue
			var other: Array = owner[n]
			if other == g or other.size() >= cap or options.has(other):
				continue
			var clash := false
			for x in other:
				if int(sol[x]) == int(sol[c]):
					clash = true
			if not clash:
				options.append(other)
		if options.is_empty():
			continue
		var into: Array = options[rng.randi_range(0, options.size() - 1)]
		into.append(c)
		owner[c] = into
		groups.erase(g)
	return groups


static func _puzzle(sol: Array, groups: Array) -> Dictionary:
	var cage: Array = []
	cage.resize(81)
	var sums: Array = []
	for k in groups.size():
		var total := 0
		for c in groups[k]:
			cage[c] = k
			total += int(sol[c])
		sums.append(total)
	return {"cage": cage, "sums": sums, "solution": sol.duplicate()}


## Local search over cage layouts. The measure is how many cells the solver's own
## propagation (cage sums, singles) leaves open: zero means the board falls to logic alone,
## which also proves the solution unique. While cells stay open, the cages around one of
## them are dealt again; a change is kept when the cost does not grow. The cost is the open
## cells plus a small charge per given digit, so singles are not the way out.
static func _repair(rng: RandomNumberGenerator, sol: Array, groups: Array, diff: int, ramp: float) -> Dictionary:
	var solver := S.new()
	var p := _puzzle(sol, groups)
	var open := _open_cells(solver, p)
	var score := _cost(open, p, diff)
	for _round in ROUNDS:
		if open.is_empty():
			return p
		var cell: int = open[rng.randi_range(0, open.size() - 1)]
		var trial := _redeal(rng, sol, groups, cell, diff, ramp)
		var q := _puzzle(sol, trial)
		var o2 := _open_cells(solver, q)
		var s2 := _cost(o2, q, diff)
		if s2 <= score:
			groups = trial
			p = q
			open = o2
			score = s2
	return {}


## Cells still empty after propagation alone (all 81 if it hits a dead end, which a real board never does).
static func _open_cells(solver: S, p: Dictionary) -> Array:
	var ok := solver.setup(p)
	var out: Array = []
	for i in 81:
		if not ok or solver.grid[i] == 0:
			out.append(i)
	return out


static func _cost(open: Array, p: Dictionary, diff: int) -> float:
	var singles := R.singletons(p)
	return open.size() + 3.0 * maxi(0, singles - MAX_GIVENS[diff]) + GIVEN_COST * singles


## The cage holding `cell` plus one neighbouring cage, dealt again at random.
static func _redeal(rng: RandomNumberGenerator, sol: Array, groups: Array, cell: int, diff: int, ramp: float) -> Array:
	var owner := {}
	for k in groups.size():
		for c in groups[k]:
			owner[c] = k
	var pick := [int(owner[cell])]
	var around: Array = []
	for c in groups[pick[0]]:
		for n in R.neighbours(c):
			if int(owner[n]) != pick[0] and not around.has(int(owner[n])):
				around.append(int(owner[n]))
	if not around.is_empty():
		pick.append(around[rng.randi_range(0, around.size() - 1)])
	var pool: Array = []
	var keep: Array = []
	for k in groups.size():
		if k in pick:
			pool.append_array(groups[k])
		else:
			keep.append(groups[k])
	keep.append_array(_grow(rng, sol, pool, diff, ramp))
	return keep


## Two connected pieces of a cage (two single cells when it has two cells).
static func _split(rng: RandomNumberGenerator, cells: Array) -> Array:
	if cells.size() == 2:
		return [[cells[0]], [cells[1]]]
	var inside := {}
	for c in cells:
		inside[c] = true
	for _try in 12:
		var want := clampi(cells.size() / 2 + rng.randi_range(-1, 1), 1, cells.size() - 1)
		var a: Array = [cells[rng.randi_range(0, cells.size() - 1)]]
		while a.size() < want:
			var frontier: Array = []
			for c in a:
				for n in R.neighbours(c):
					if inside.has(n) and not a.has(n) and not frontier.has(n):
						frontier.append(n)
			if frontier.is_empty():
				break
			a.append(frontier[rng.randi_range(0, frontier.size() - 1)])
		var b: Array = []
		for c in cells:
			if not a.has(c):
				b.append(c)
		if not b.is_empty() and R._connected(b):
			return [a, b]
	# A connected shape always has a cell whose removal keeps the rest connected.
	for c in cells:
		var rest: Array = cells.duplicate()
		rest.erase(c)
		if R._connected(rest):
			return [[c], rest]
	return [cells]
