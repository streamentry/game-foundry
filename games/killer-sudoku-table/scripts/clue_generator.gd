extends RefCounted
## Makes Dots and Operators boards: the 60 baked ones of each mode (dev/bake_modes.gd) and the
## endless ones after them. The same (mode, seed, diff) always gives the same board.
## Every board is finished by logic alone (clue_logic.gd), which also proves it has one answer.

const R = preload("res://scripts/rules.gd")
const C = preload("res://scripts/clues.gd")
const CL = preload("res://scripts/clue_logic.gd")
const G = preload("res://scripts/generator.gd")

## Dots: the deepest logic a board may need, and the fewest starting numbers it is cut down to.
const DOT_TIER := [1, 2, 2]
const DOT_FLOOR := [26, 10, 0]
## The floor drops by the seed's remainder, so a tier holds boards with fewer and fewer numbers.
const DOT_SPREAD := [9, 6, 1]
## Operators: cage sizes 1..4, most single squares, deepest logic.
const OPS_MIX := [[0.14, 0.66, 0.20, 0.0], [0.05, 0.60, 0.33, 0.02], [0.02, 0.46, 0.46, 0.06]]
const OPS_SINGLES := [12, 6, 3]
const OPS_TIER := [1, 2, 2]
const OPS_ROUNDS := 2500
const ATTEMPTS := 40
## Fewest steps that need the deepest logic, so Hard is really harder; fewest cages of each sign.
const DEEP_MIN := {"dots": [0, 1, 4], "ops": [0, 1, 3]}
const EACH_SIGN := 3


static func make(mode: String, seed_no: int, diff: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no * 7919 + diff * 101 + (1 if mode == "dots" else 2)
	for _attempt in ATTEMPTS:
		var p := _dots(rng, seed_no, diff) if mode == "dots" else _ops(rng, seed_no, diff)
		if not p.is_empty() and _accept(p, diff):
			return p
	return {}


static func _accept(p: Dictionary, diff: int) -> bool:
	var prof := CL.profile(p)
	if prof.is_empty() or prof[2] < DEEP_MIN[p["mode"]][diff]:
		return false
	return p["mode"] == "dots" or C.SIGNS.keys().all(func(op: String) -> bool: return op == "" or p["ops"].count(op) >= EACH_SIGN)


static func _shuffled(rng: RandomNumberGenerator, items: Array) -> Array:
	var out := items.duplicate()
	for j in range(out.size() - 1, 0, -1):
		var k := rng.randi_range(0, j)
		var t: Variant = out[j]
		out[j] = out[k]
		out[k] = t
	return out


static func _dots(rng: RandomNumberGenerator, seed_no: int, diff: int) -> Dictionary:
	var sol := G.random_grid(rng)
	var p := C.dots_puzzle(sol, range(81), diff, seed_no)
	var least: int = DOT_FLOOR[diff] - seed_no % int(DOT_SPREAD[diff])
	for c in _shuffled(rng, range(81)):
		if p["givens"].size() <= least:
			break
		var before: Array = p["givens"]
		p["givens"] = before.filter(func(x: int) -> bool: return x != c)
		if not R.is_full(CL.closure(p, C.start_values(p), DOT_TIER[diff])):
			p["givens"] = before
	return p


static func _ops(rng: RandomNumberGenerator, seed_no: int, diff: int) -> Dictionary:
	var sol := G.random_grid(rng)
	var groups := _grow(rng, sol, range(81), diff)
	var ops: Array = groups.map(func(g: Array) -> String: return _sign(rng, sol, g))
	var p := C.ops_puzzle(sol, groups, ops, diff, seed_no)
	var open := _open(p, diff)
	var score := _cost(open, p, diff)
	for _round in OPS_ROUNDS:
		if open.is_empty() and R.singletons(p) <= OPS_SINGLES[diff]:
			return p
		# Work on a stuck square, or on a single square when there are too many of those.
		var spots := open if not open.is_empty() else _singles(p)
		var cell: int = spots[rng.randi_range(0, spots.size() - 1)]
		var trial := _redeal(rng, sol, groups, ops, cell, diff)
		var q := C.ops_puzzle(sol, trial[0], trial[1], diff, seed_no)
		var o := _open(q, diff)
		var s := _cost(o, q, diff)
		if s <= score:
			groups = trial[0]
			ops = trial[1]
			p = q
			open = o
			score = s
	return {}


static func _open(p: Dictionary, diff: int) -> Array:
	var v := CL.closure(p, C.start_values(p), OPS_TIER[diff])
	return range(81).filter(func(i: int) -> bool: return v[i] == 0)


static func _singles(p: Dictionary) -> Array:
	var out: Array = []
	for g in R.cage_cells(p):
		if g.size() == 1:
			out.append(g[0])
	return out


static func _cost(open: Array, p: Dictionary, diff: int) -> float:
	var singles := R.singletons(p)
	return open.size() + 4.0 * maxi(0, singles - OPS_SINGLES[diff]) + 0.1 * singles


static func _sign(rng: RandomNumberGenerator, sol: Array, group: Array) -> String:
	if group.size() == 1:
		return ""
	var digits: Array = group.map(func(c: int) -> int: return int(sol[c]))
	if group.size() == 2:
		var roll := rng.randf()
		if C.target_of("/", digits) > 0 and roll < 0.6:
			return "/"
		if roll < 0.5:
			return "-"
		return "x" if roll < 0.8 else "+"
	return "x" if group.size() == 3 and rng.randf() < 0.5 else "+"


static func _grow(rng: RandomNumberGenerator, sol: Array, pool: Array, diff: int) -> Array:
	var free := {}
	for c in pool:
		free[c] = true
	var groups: Array = []
	for start in _shuffled(rng, pool):
		if not free.has(start):
			continue
		free.erase(start)
		var roll := rng.randf()
		var want := 1
		var acc := 0.0
		for s in 4:
			acc += OPS_MIX[diff][s]
			if roll <= acc:
				want = s + 1
				break
		var cells: Array = [start]
		var seen: int = R.bit(sol[start])
		while cells.size() < want:
			var edge: Array = []
			for c in cells:
				for n in R.neighbours(c):
					if free.has(n) and not (seen & R.bit(sol[n])) and not edge.has(n):
						edge.append(n)
			if edge.is_empty():
				break
			var pick: int = edge[rng.randi_range(0, edge.size() - 1)]
			cells.append(pick)
			free.erase(pick)
			seen |= R.bit(sol[pick])
		groups.append(cells)
	return groups


## The cage holding `cell` and up to two cages beside it, dealt again.
static func _redeal(rng: RandomNumberGenerator, sol: Array, groups: Array, ops: Array, cell: int, diff: int) -> Array:
	var owner := {}
	for k in groups.size():
		for c in groups[k]:
			owner[c] = k
	var pick := {owner[cell]: true}
	var around := {}
	for c in groups[owner[cell]]:
		for n in R.neighbours(c):
			around[owner[n]] = true
	for k in _shuffled(rng, around.keys()).slice(0, rng.randi_range(1, 2)):
		pick[k] = true
	var pool: Array = []
	var keep: Array = []
	var signs: Array = []
	for k in groups.size():
		if pick.has(k):
			pool.append_array(groups[k])
		else:
			keep.append(groups[k])
			signs.append(ops[k])
	for g in _grow(rng, sol, pool, diff):
		keep.append(g)
		signs.append(_sign(rng, sol, g))
	return [keep, signs]
