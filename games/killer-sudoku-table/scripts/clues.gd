extends RefCounted
## Rules of the two extra modes, on the same 9x9 grid as the cages. Pure data, no scene.
##   dots       {"mode": "dots", "links": per cell [[neighbour, kind], ...], "givens": [cells]}
##              WHITE: the two numbers are one apart. BLACK: one is double the other.
##              GAP (no dot): neither is true. Every border is judged, so a gap is a clue too.
##   operators  {"mode": "ops", "cage": cage per cell, "sums": target per cage, "ops": sign per cage}
##              the cage's different numbers make the target with that sign; - and / take two squares.
## Both also carry "solution", "diff" and "seed"; dots boards keep "cage" and "sums" empty.

const R = preload("res://scripts/rules.gd")

const GAP := 0
const WHITE := 1
const BLACK := 2
const ANY := 3  # no information; only tests use it
const SIGNS := {"+": "+", "-": "−", "x": "×", "/": "÷", "": ""}

static var _allow: Array = []
static var _sets := {}


# ── dots ────────────────────────────────────────────────────────────────────
static func fits(kind: int, a: int, b: int) -> bool:
	var white := absi(a - b) == 1
	var black := a == 2 * b or b == 2 * a
	match kind:
		WHITE:
			return white
		BLACK:
			return black
		GAP:
			return not white and not black
	return true


## Digits a neighbour may hold when this square holds any digit of `mask`.
static func partners(kind: int, mask: int) -> int:
	if _allow.is_empty():
		for k in 4:
			var row := PackedInt32Array()
			row.resize(512)
			for m in range(1, 512):
				for a in R.digits_of(m):
					for b in range(1, 10):
						if fits(k, a, b):
							row[m] |= R.bit(b)
			_allow.append(row)
	return _allow[kind][mask]


static func dots_puzzle(sol: Array, givens: Array, diff: int, seed_no: int) -> Dictionary:
	var links: Array = []
	for _i in R.CELLS:
		links.append([])
	for i in R.CELLS:
		for n in R.neighbours(i):
			if n < i:
				continue
			var a := int(sol[i])
			var b := int(sol[n])
			var kind := GAP
			if fits(WHITE, a, b) and fits(BLACK, a, b):
				# 1 beside 2 is both; the sheet shows one dot, picked by the square.
				kind = BLACK if (i + n + seed_no) % 3 != 0 else WHITE
			elif fits(WHITE, a, b):
				kind = WHITE
			elif fits(BLACK, a, b):
				kind = BLACK
			links[i].append([n, kind])
			links[n].append([i, kind])
	return {"mode": "dots", "links": links, "givens": givens.duplicate(), "cage": [], "sums": [],
		"solution": sol.duplicate(), "diff": diff, "seed": seed_no}


# ── operators ───────────────────────────────────────────────────────────────
static func ops_puzzle(sol: Array, groups: Array, ops: Array, diff: int, seed_no: int) -> Dictionary:
	var cage: Array = []
	cage.resize(R.CELLS)
	var targets: Array = []
	for k in groups.size():
		var digits: Array = []
		for c in groups[k]:
			cage[c] = k
			digits.append(int(sol[c]))
		targets.append(target_of(ops[k], digits))
	return {"mode": "ops", "cage": cage, "sums": targets, "ops": ops.duplicate(), "givens": [],
		"solution": sol.duplicate(), "diff": diff, "seed": seed_no}


## What `digits` make with `op`, or -1 when the sign cannot be used on them.
static func target_of(op: String, digits: Array) -> int:
	if digits.is_empty():
		return -1
	var total := 0
	var product := 1
	for d in digits:
		total += int(d)
		product *= int(d)
	match op:
		"":
			return total if digits.size() == 1 else -1
		"+":
			return total if digits.size() > 1 else -1
		"x":
			return product if digits.size() > 1 else -1
		"-":
			return absi(int(digits[0]) - int(digits[1])) if digits.size() == 2 else -1
		"/":
			if digits.size() != 2:
				return -1
			var hi := maxi(digits[0], digits[1])
			var lo := mini(digits[0], digits[1])
			return hi / lo if hi % lo == 0 else -1
	return -1


## Digit sets (as masks) of `size` different digits that make `target` with `op`.
static func sets_for(op: String, target: int, size: int) -> Array:
	var key := "%s%d/%d" % [op, target, size]
	if not _sets.has(key):
		var out: Array = []
		for m in range(1, 512):
			if R.pop(m) == size and target_of(op, R.digits_of(m)) == target:
				out.append(m)
		_sets[key] = out
	return _sets[key]


static func cage_text(op: String, target: int) -> String:
	return str(target) + str(SIGNS.get(op, ""))


## "3− = 4−1, 5−2, 6−3 +3 more": the sets that still fit a cage. Wordless apart from "more".
static func sets_line(p: Dictionary, cell: int, vals: Array, max_shown: int = 3) -> String:
	var k := int(p["cage"][cell])
	var cells: Array = R.cage_cells(p)[k]
	if cells.size() < 2:
		return ""
	var used := 0
	for c in cells:
		if int(vals[c]) != 0:
			used |= R.bit(int(vals[c]))
	var op: String = p["ops"][k]
	var parts: Array[String] = []
	var more := 0
	for m in sets_for(op, int(p["sums"][k]), cells.size()):
		if m & used != used:
			continue
		if parts.size() >= max_shown:
			more += 1
			continue
		var digits := R.digits_of(m)
		if op in ["-", "/"]:
			digits.reverse()
		parts.append(str(SIGNS[op]).join(PackedStringArray(digits.map(func(d: int) -> String: return str(d)))))
	if parts.is_empty():
		return ""
	var line := "%s = %s" % [cage_text(op, int(p["sums"][k])), ", ".join(parts)]
	return line if more == 0 else line + " " + R.I18n.t("+%d more") % more


# ── both ────────────────────────────────────────────────────────────────────
## The board as dealt: starting numbers on a dots board, otherwise empty.
static func start_values(p: Dictionary) -> Array:
	var v: Array = []
	v.resize(R.CELLS)
	v.fill(0)
	for c in p.get("givens", []):
		v[c] = int(p["solution"][c])
	return v


static func _ints(v: Variant, size: int, lo: int, hi: int) -> bool:
	if not v is Array or (size >= 0 and v.size() != size):
		return false
	return v.all(func(x: Variant) -> bool: return (x is int or x is float) and int(x) >= lo and int(x) <= hi)


static func valid(p: Variant) -> bool:
	if not p is Dictionary or not _ints(p.get("solution"), R.CELLS, 1, 9) or not R.valid_grid(p["solution"]):
		return false
	var sol: Array = p["solution"]
	if p.get("mode") == "dots":
		if not _ints(p.get("givens"), -1, 0, R.CELLS - 1) or not p.get("links") is Array or p["links"].size() != R.CELLS:
			return false
		for i in R.CELLS:
			if (p["links"][i] as Array).size() != R.neighbours(i).size():
				return false
			for link in p["links"][i]:
				if not R.neighbours(i).has(link[0]) or not fits(link[1], sol[i], sol[link[0]]):
					return false
		return true
	if p.get("mode") != "ops" or not p.get("sums") is Array or not p.get("ops") is Array:
		return false
	var n: int = p["sums"].size()
	if n == 0 or p["ops"].size() != n or not _ints(p.get("cage"), R.CELLS, 0, n - 1):
		return false
	var cells := R.cage_cells(p)
	for k in n:
		var group: Array = cells[k]
		if group.is_empty() or group.size() > 4 or not R._connected(group):
			return false
		var digits: Array = group.map(func(c: int) -> int: return int(sol[c]))
		var seen := {}
		for d in digits:
			seen[d] = true
		if seen.size() != digits.size() or target_of(str(p["ops"][k]), digits) != int(p["sums"][k]):
			return false
	return true


## Squares that break a rule right now: repeats, a dot or gap that is not true, or a full
## cage that does not make its number.
static func conflicts(p: Dictionary, vals: Array) -> Array:
	var bad := {}
	for u in R.units():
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
	if p["mode"] == "dots":
		for i in R.CELLS:
			for link in p["links"][i]:
				if int(vals[i]) != 0 and int(vals[link[0]]) != 0 and not fits(link[1], int(vals[i]), int(vals[link[0]])):
					bad[i] = true
		return bad.keys()
	var cells := R.cage_cells(p)
	for k in cells.size():
		var mask := 0
		var filled := 0
		for c in cells[k]:
			if int(vals[c]) != 0:
				filled += 1
				mask |= R.bit(int(vals[c]))
		if filled == 0:
			continue
		var ok: bool = R.pop(mask) == filled and sets_for(p["ops"][k], int(p["sums"][k]), cells[k].size()).any(func(m: int) -> bool: return m & mask == mask)
		if not ok:
			for c in cells[k]:
				if int(vals[c]) != 0:
					bad[c] = true
	return bad.keys()
