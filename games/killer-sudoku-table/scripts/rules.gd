extends RefCounted
## Killer Sudoku rules: pure data helpers, no scene. A puzzle is a Dictionary:
##   {"cage": Array[81 ints] cage index per cell, "sums": Array[int] per cage,
##    "solution": Array[81 ints 1..9], "diff": 0..2, "seed": int}
## Cells are numbered 0..80, row-major. Digits are 1..9, 0 means empty.
## Standard Killer Sudoku: every row, column and 3x3 box holds 1..9 once, and the
## cells of a dashed cage hold different digits that add up to the cage's sum.

const N := 9
const CELLS := 81
const FULL := 511  # bitmask of digits 1..9 (bit d-1)
const DIFFS := ["Easy", "Medium", "Hard"]

static var _pop := PackedByteArray()
static var _units: Array = []
static var _peers: Array = []


static func row(i: int) -> int:
	return i / 9


static func col(i: int) -> int:
	return i % 9


static func box(i: int) -> int:
	return (i / 27) * 3 + (i % 9) / 3


static func pop(mask: int) -> int:
	if _pop.is_empty():
		_pop.resize(512)
		for m in 512:
			var n := 0
			var x := m
			while x > 0:
				n += x & 1
				x >>= 1
			_pop[m] = n
	return _pop[mask & 511]


static func bit(d: int) -> int:
	return 1 << (d - 1)


static func digits_of(mask: int) -> Array:
	var out: Array = []
	for d in range(1, 10):
		if mask & bit(d):
			out.append(d)
	return out


## 27 units: rows 0..8, columns 9..17, boxes 18..26. Each is an Array of 9 cell indices.
static func units() -> Array:
	if _units.is_empty():
		for r in 9:
			var u: Array = []
			for c in 9:
				u.append(r * 9 + c)
			_units.append(u)
		for c in 9:
			var u: Array = []
			for r in 9:
				u.append(r * 9 + c)
			_units.append(u)
		for b in 9:
			var u: Array = []
			for k in 9:
				u.append(((b / 3) * 3 + k / 3) * 9 + (b % 3) * 3 + k % 3)
			_units.append(u)
	return _units


static func unit_name(u: int) -> String:
	if u < 9:
		return "row"
	if u < 18:
		return "column"
	return "box"


## For each cell, the PackedInt32Array of the 20 cells sharing a row, column or box.
static func peers() -> Array:
	if _peers.is_empty():
		for i in CELLS:
			var seen := {}
			for u in [row(i), 9 + col(i), 18 + box(i)]:
				for c in units()[u]:
					if c != i:
						seen[c] = true
			var p := PackedInt32Array()
			for c in seen:
				p.append(c)
			_peers.append(p)
	return _peers


static func neighbours(i: int) -> Array:
	var out: Array = []
	if i >= 9:
		out.append(i - 9)
	if i < 72:
		out.append(i + 9)
	if i % 9 > 0:
		out.append(i - 1)
	if i % 9 < 8:
		out.append(i + 1)
	return out


# ── cages ───────────────────────────────────────────────────────────────────
static func cage_count(p: Dictionary) -> int:
	return (p["sums"] as Array).size()


static func cage_cells(p: Dictionary) -> Array:
	var out: Array = []
	for _k in cage_count(p):
		out.append([])
	var cage: Array = p["cage"]
	for i in CELLS:
		out[int(cage[i])].append(i)
	return out


## The cell that carries the cage's sum label: topmost, then leftmost.
static func anchor(cells: Array) -> int:
	var best: int = cells[0]
	for c in cells:
		if c < best:
			best = c
	return best


static func singletons(p: Dictionary) -> int:
	var n := 0
	for cells in cage_cells(p):
		if (cells as Array).size() == 1:
			n += 1
	return n


static func max_cage(p: Dictionary) -> int:
	var m := 0
	for cells in cage_cells(p):
		m = maxi(m, (cells as Array).size())
	return m


# ── validity ────────────────────────────────────────────────────────────────
## True when `grid` (81 ints, 1..9) is a complete valid sudoku.
static func valid_grid(grid: Array) -> bool:
	if grid.size() != CELLS:
		return false
	for u in units():
		var seen := 0
		for c in u:
			var d := int(grid[c])
			if d < 1 or d > 9 or seen & bit(d):
				return false
			seen |= bit(d)
	return true


## Structural check of a puzzle (used on load and by tests): sizes, connected cages,
## distinct digits in a cage, sums matching the solution.
static func valid_puzzle(p: Variant) -> bool:
	if not p is Dictionary:
		return false
	var cage: Variant = p.get("cage")
	var sums: Variant = p.get("sums")
	var sol: Variant = p.get("solution")
	if not (cage is Array and sums is Array and sol is Array):
		return false
	if cage.size() != CELLS or sol.size() != CELLS or sums.is_empty() or sums.size() > CELLS:
		return false
	for v in cage:
		if not (v is int or v is float) or int(v) < 0 or int(v) >= sums.size():
			return false
	for v in sol:
		if not (v is int or v is float) or int(v) < 1 or int(v) > 9:
			return false
	for v in sums:
		if not (v is int or v is float) or int(v) < 1 or int(v) > 45:
			return false
	if not valid_grid(sol):
		return false
	var cells := cage_cells(p)
	for k in cells.size():
		var group: Array = cells[k]
		if group.is_empty() or group.size() > 9 or not _connected(group):
			return false
		var total := 0
		var seen := 0
		for c in group:
			var d := int(sol[c])
			if seen & bit(d):
				return false
			seen |= bit(d)
			total += d
		if total != int(sums[k]):
			return false
	return true


static func _connected(group: Array) -> bool:
	var inside := {}
	for c in group:
		inside[c] = true
	var seen := {group[0]: true}
	var stack: Array = [group[0]]
	while not stack.is_empty():
		var c: int = stack.pop_back()
		for n in neighbours(c):
			if inside.has(n) and not seen.has(n):
				seen[n] = true
				stack.append(n)
	return seen.size() == group.size()


# ── play state helpers ──────────────────────────────────────────────────────
## Cells whose digit is not the solution's digit.
static func mistakes(p: Dictionary, vals: Array) -> Array:
	var out: Array = []
	var sol: Array = p["solution"]
	for i in CELLS:
		if int(vals[i]) != 0 and int(vals[i]) != int(sol[i]):
			out.append(i)
	return out


static func is_full(vals: Array) -> bool:
	for v in vals:
		if int(v) == 0:
			return false
	return true


static func is_solved(p: Dictionary, vals: Array) -> bool:
	var sol: Array = p["solution"]
	for i in CELLS:
		if int(vals[i]) != int(sol[i]):
			return false
	return true


## Cells that break a rule right now: a repeated digit in a row, column, box or cage,
## or a full cage whose sum is wrong.
static func conflicts(p: Dictionary, vals: Array) -> Array:
	var bad := {}
	for u in units():
		var first := {}
		for c in u:
			var d := int(vals[c])
			if d == 0:
				continue
			if first.has(d):
				bad[c] = true
				bad[first[d]] = true
			else:
				first[d] = c
	var cells := cage_cells(p)
	for k in cells.size():
		var seen := {}
		var total := 0
		var filled := 0
		for c in cells[k]:
			var d := int(vals[c])
			if d == 0:
				continue
			filled += 1
			total += d
			if seen.has(d):
				bad[c] = true
				bad[seen[d]] = true
			else:
				seen[d] = c
		if filled > 0 and (total > int(p["sums"][k]) or (filled == (cells[k] as Array).size() and total != int(p["sums"][k]))):
			for c in cells[k]:
				if int(vals[c]) != 0:
					bad[c] = true
	return bad.keys()


static func count_digit(vals: Array, d: int) -> int:
	var n := 0
	for v in vals:
		if int(v) == d:
			n += 1
	return n


static func cage_label(p: Dictionary, cell: int) -> String:
	return "cage total %d" % int(p["sums"][int(p["cage"][cell])])
