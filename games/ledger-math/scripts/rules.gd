extends RefCounted
## Ledger: Math Crossword rules (DESIGN.md §Rules). Static, pure and seeded.
## Grid of size n: number cells sit where row and column are both even; odd/odd
## cells are blank. Each even row and each even column is one equation: operands
## at even positions, operators at odd positions, "=" at n-2, result at n-1.
## Operators are stored as "+", "-", "*" and "/" (the screen shows + − × ÷).
## Puzzle dictionary: difficulty, seed, n, max, ops (n×n strings), cells (n×n
## givens, 0 where blank or not a number), solution (n×n), blanks ([row, col]
## pairs, row-major), tray (multiset of the blanked numbers, shuffled).

const SPECS := [
	{"name": "Gentle", "n": 5, "ops": ["+", "-"], "max": 20, "blanks": 4},
	{"name": "Standard", "n": 5, "ops": ["+", "-", "*"], "max": 50, "blanks": 6},
	{"name": "Tough", "n": 7, "ops": ["+", "-", "*", "/"], "max": 99, "blanks": 10, "block": 30},
]
const MAX_SALTS := 64
const BLOCK_TRIES := 300
const BLANK_SETS := 6


static func spec(difficulty: int) -> Dictionary:
	return SPECS[clampi(difficulty, 0, SPECS.size() - 1)]


## Deterministic puzzle for (difficulty, seed). Returns {} only if every salt fails,
## which the tests guard against; callers treat {} as "try another seed".
static func generate(difficulty: int, seed_value: int) -> Dictionary:
	var d := clampi(difficulty, 0, SPECS.size() - 1)
	var sp: Dictionary = SPECS[d]
	for salt in range(MAX_SALTS):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value, d, salt]) & 0x7fffffff
		var sol := _solution(rng, sp)
		if sol.is_empty():
			continue
		var puzzle := _blank_puzzle(rng, sp, sol, d, seed_value)
		if not puzzle.is_empty():
			return puzzle
	return {}


## Evaluates operands joined by ops with standard order of operations (× ÷ before
## + −, then left to right). Every term, running total and operand must be a
## positive integer no larger than limit, and every ÷ must be exact.
## Returns -1 when the expression is invalid.
static func evaluate(operands: Array, ops: Array, limit: int = 99) -> int:
	if operands.is_empty() or operands.size() != ops.size() + 1:
		return -1
	for x in operands:
		if not (x is int) or x < 1 or x > limit:
			return -1
	var terms: Array = []
	var sign := 1
	var cur: int = operands[0]
	for i in ops.size():
		var nxt: int = operands[i + 1]
		var op: String = ops[i]
		if op == "*":
			cur *= nxt
		elif op == "/":
			if cur % nxt != 0:
				return -1
			cur /= nxt
		elif op == "+" or op == "-":
			terms.append([sign, cur])
			sign = 1 if op == "+" else -1
			cur = nxt
		else:
			return -1
		if cur < 1 or cur > limit:
			return -1
	terms.append([sign, cur])
	var total := 0
	for t in terms:
		total += int(t[0]) * int(t[1])
		if total < 1 or total > limit:
			return -1
	return total


## All equations of a puzzle, rows first then columns. Each entry:
## {axis: "row"|"col", line, cells: [[r, c]...] (operands then result), ops: [...]}
static func equations(p: Dictionary) -> Array:
	var n: int = p["n"]
	var ops: Array = p["ops"]
	var out: Array = []
	for line in range(0, n, 2):
		var cells: Array = []
		for c in range(0, n - 2, 2):
			cells.append([line, c])
		cells.append([line, n - 1])
		var op_list: Array = []
		for c in range(1, n - 2, 2):
			op_list.append(ops[line][c])
		out.append({"axis": "row", "line": line, "cells": cells, "ops": op_list})
	for line in range(0, n, 2):
		var cells_c: Array = []
		for r in range(0, n - 2, 2):
			cells_c.append([r, line])
		cells_c.append([n - 1, line])
		var op_c: Array = []
		for r in range(1, n - 2, 2):
			op_c.append(ops[r][line])
		out.append({"axis": "col", "line": line, "cells": cells_c, "ops": op_c})
	return out


## Checks a board. placed is an n×n grid of the numbers currently in the number cells
## (givens included, 0 = empty). complete: every blank holds a number.
## wrong_equations: indices (into equations()) whose numbers are all present but do
## not balance. solved: complete with no wrong equation.
static func check(p: Dictionary, placed: Array) -> Dictionary:
	var complete := true
	for b in p["blanks"]:
		if int(placed[b[0]][b[1]]) == 0:
			complete = false
	var wrong: Array = []
	var eqs := equations(p)
	for e in eqs.size():
		if equation_state(p, placed, eqs[e]) == "wrong":
			wrong.append(e)
	return {"complete": complete, "solved": complete and wrong.is_empty(), "wrong_equations": wrong}


## "open" while a number is missing, "ok" when the line balances, "wrong" otherwise.
static func equation_state(p: Dictionary, placed: Array, eq: Dictionary) -> String:
	var vals: Array = []
	for cell in eq["cells"]:
		var v: int = int(placed[cell[0]][cell[1]])
		if v == 0:
			return "open"
		vals.append(v)
	var operands := vals.slice(0, vals.size() - 1)
	return "ok" if evaluate(operands, eq["ops"], int(p["max"])) == vals[vals.size() - 1] else "wrong"


## Number of distinct ways to write the tray tiles into the blanks so every equation
## balances. Identical tiles are not told apart. Stops counting at limit.
static func count_solutions(p: Dictionary, limit: int = 2) -> int:
	var eqs := equations(p)
	var blanks: Array = p["blanks"]
	var grid: Array = []
	for row in p["cells"]:
		grid.append(row.duplicate())
	var counts := {}
	for v in p["tray"]:
		counts[int(v)] = int(counts.get(int(v), 0)) + 1
	var blank_eqs: Array = []
	var unknown: Array = []
	for e in eqs.size():
		unknown.append(0)
	for b in blanks:
		var list: Array = []
		for e in eqs.size():
			for cell in eqs[e]["cells"]:
				if cell[0] == b[0] and cell[1] == b[1]:
					list.append(e)
					unknown[e] += 1
					break
		blank_eqs.append(list)
	var ctx := {"grid": grid, "blanks": blanks, "order": _search_order(blank_eqs, unknown),
		"blank_eqs": blank_eqs, "unknown": unknown, "eqs": eqs, "counts": counts,
		"limit": limit, "found": 0, "max": int(p["max"])}
	_search(ctx, 0)
	return int(ctx["found"])


static func _search_order(blank_eqs: Array, unknown_start: Array) -> Array:
	var left: Array = []
	for b in blank_eqs.size():
		left.append(b)
	var unk: Array = unknown_start.duplicate()
	var order: Array = []
	while not left.is_empty():
		var best := -1
		var best_score := 1 << 30
		for b in left:
			var score := 1 << 20
			for e in blank_eqs[b]:
				score = mini(score, int(unk[e]))
			if score < best_score:
				best_score = score
				best = b
		order.append(best)
		left.erase(best)
		for e in blank_eqs[best]:
			unk[e] -= 1
	return order


static func _search(ctx: Dictionary, depth: int) -> void:
	if int(ctx["found"]) >= int(ctx["limit"]):
		return
	var order: Array = ctx["order"]
	if depth == order.size():
		ctx["found"] = int(ctx["found"]) + 1
		return
	var b: int = order[depth]
	var cell: Array = ctx["blanks"][b]
	var grid: Array = ctx["grid"]
	var counts: Dictionary = ctx["counts"]
	var unknown: Array = ctx["unknown"]
	var eqs_of: Array = ctx["blank_eqs"][b]
	for v in counts.keys():
		if int(counts[v]) <= 0:
			continue
		grid[cell[0]][cell[1]] = v
		counts[v] = int(counts[v]) - 1
		for e in eqs_of:
			unknown[e] = int(unknown[e]) - 1
		var ok := true
		for e in eqs_of:
			if int(unknown[e]) == 0 and not _holds(ctx["eqs"][e], grid, int(ctx["max"])):
				ok = false
		if ok:
			_search(ctx, depth + 1)
		for e in eqs_of:
			unknown[e] = int(unknown[e]) + 1
		counts[v] = int(counts[v]) + 1
		grid[cell[0]][cell[1]] = 0
		if int(ctx["found"]) >= int(ctx["limit"]):
			return


static func _holds(eq: Dictionary, grid: Array, mx: int) -> bool:
	var vals: Array = []
	for cell in eq["cells"]:
		vals.append(int(grid[cell[0]][cell[1]]))
	var operands := vals.slice(0, vals.size() - 1)
	return evaluate(operands, eq["ops"], mx) == vals[vals.size() - 1]


# ── generation ──────────────────────────────────────────────────────────────

## Builds a full solution: a (m-1)×(m-1) block of operands, one balanced line per
## row and column, and a shared bottom-right number that both the last row and the
## last column reach. Block operands stay at or below "block" (Tough: 30) so that a
## valid line is common; results may still reach the difficulty's max.
## Returns {grid, ops} as n×n arrays, or {} after BLOCK_TRIES.
static func _solution(rng: RandomNumberGenerator, sp: Dictionary) -> Dictionary:
	var n: int = sp["n"]
	var m := (n + 1) / 2
	var k := m - 1
	var mx: int = sp["max"]
	var hi: int = int(sp.get("block", mx))
	var ops: Array = sp["ops"]
	for attempt in range(BLOCK_TRIES):
		var block: Array = []
		for i in k:
			var row: Array = []
			for j in k:
				row.append(rng.randi_range(1, hi))
			block.append(row)
		var picks_r := _picks(rng, block, ops, mx, false)
		var picks_c := _picks(rng, block, ops, mx, true)
		if picks_r.is_empty() or picks_c.is_empty():
			continue
		var rvals: Array = []
		var cvals: Array = []
		for p in picks_r:
			rvals.append(p["value"])
		for p in picks_c:
			cvals.append(p["value"])
		var end_row := _line_options(cvals, ops, mx)
		var end_col := _line_options(rvals, ops, mx)
		var common := _common_values(end_row, end_col)
		if common.is_empty():
			continue
		var t: int = common[rng.randi_range(0, common.size() - 1)]
		var end_row_pick := _pick_with(rng, end_row, t)
		var end_col_pick := _pick_with(rng, end_col, t)
		return _assemble(n, block, rvals, cvals, t, picks_r, picks_c, end_row_pick, end_col_pick)
	return {}


static func _assemble(n: int, block: Array, rvals: Array, cvals: Array, t: int,
		picks_r: Array, picks_c: Array, end_row: Dictionary, end_col: Dictionary) -> Dictionary:
	var k := block.size()
	var m := k + 1
	var grid := _zero_grid(n)
	var opg: Array = []
	for r in n:
		var row: Array = []
		row.resize(n)
		row.fill("")
		opg.append(row)
	for i in m:
		for j in m:
			var v: int
			if i < k and j < k:
				v = block[i][j]
			elif i < k:
				v = rvals[i]
			elif j < k:
				v = cvals[j]
			else:
				v = t
			grid[2 * i][2 * j] = v
	for i in m:
		var combo: Array = picks_r[i]["combo"] if i < k else end_row["combo"]
		for q in combo.size():
			opg[2 * i][2 * q + 1] = combo[q]
		opg[2 * i][n - 2] = "="
	for j in m:
		var combo_c: Array = picks_c[j]["combo"] if j < k else end_col["combo"]
		for q in combo_c.size():
			opg[2 * q + 1][2 * j] = combo_c[q]
		opg[n - 2][2 * j] = "="
	return {"grid": grid, "ops": opg}


static func _picks(rng: RandomNumberGenerator, block: Array, ops: Array, mx: int, by_column: bool) -> Array:
	var out: Array = []
	var k := block.size()
	for i in k:
		var operands: Array = []
		for j in k:
			operands.append(block[j][i] if by_column else block[i][j])
		var opts := _line_options(operands, ops, mx)
		if opts.is_empty():
			return []
		out.append(opts[rng.randi_range(0, opts.size() - 1)])
	return out


## Every operator combination that makes these operands a valid line.
static func _line_options(operands: Array, ops: Array, mx: int) -> Array:
	var out: Array = []
	var slots := operands.size() - 1
	var base := ops.size()
	var total := 1
	for s in slots:
		total *= base
	for code in total:
		var combo: Array = []
		var c := code
		for s in slots:
			combo.append(ops[c % base])
			c /= base
		var v := evaluate(operands, combo, mx)
		if v > 0:
			out.append({"combo": combo, "value": v})
	return out


static func _common_values(a: Array, b: Array) -> Array:
	var in_a := {}
	for opt in a:
		in_a[int(opt["value"])] = true
	var out: Array = []
	for opt in b:
		var v := int(opt["value"])
		if in_a.has(v) and not out.has(v):
			out.append(v)
	out.sort()
	return out


static func _pick_with(rng: RandomNumberGenerator, opts: Array, t: int) -> Dictionary:
	var matches: Array = []
	for opt in opts:
		if int(opt["value"]) == t:
			matches.append(opt)
	return matches[rng.randi_range(0, matches.size() - 1)]


## Places the solution's blanks: removes the chosen blank numbers from the givens,
## then reveals extra givens (fewest first) until the puzzle has exactly one solution.
static func _blank_puzzle(rng: RandomNumberGenerator, sp: Dictionary, sol: Dictionary, d: int, seed_value: int) -> Dictionary:
	var n: int = sp["n"]
	var numbers: Array = []
	for r in range(0, n, 2):
		for c in range(0, n, 2):
			numbers.append([r, c])
	var want: int = sp["blanks"]
	var best: Dictionary = {}
	var best_reveals := 1 << 30
	for attempt in BLANK_SETS:
		var idx: Array = []
		for i in numbers.size():
			idx.append(i)
		_shuffle(idx, rng)
		var chosen := {}
		for i in want:
			chosen[idx[i]] = true
		var blanks: Array = []
		for i in numbers.size():
			if chosen.has(i):
				blanks.append(numbers[i].duplicate())
		var reveals := 0
		var puzzle: Dictionary = {}
		while true:
			puzzle = _assemble_puzzle(sp, sol, d, seed_value, blanks)
			var cnt := count_solutions(puzzle, 2)
			if cnt == 0:
				return {}
			if cnt == 1:
				break
			blanks.remove_at(rng.randi_range(0, blanks.size() - 1))
			reveals += 1
		if reveals < best_reveals:
			best = puzzle
			best_reveals = reveals
		if reveals == 0:
			break
	if best.is_empty():
		return {}
	_shuffle(best["tray"], rng)
	return best


static func _assemble_puzzle(sp: Dictionary, sol: Dictionary, d: int, seed_value: int, blanks: Array) -> Dictionary:
	var n: int = sp["n"]
	var grid: Array = sol["grid"]
	var cells := _zero_grid(n)
	var solution := _zero_grid(n)
	for r in range(0, n, 2):
		for c in range(0, n, 2):
			solution[r][c] = grid[r][c]
			cells[r][c] = grid[r][c]
	var tray: Array = []
	for b in blanks:
		cells[b[0]][b[1]] = 0
		tray.append(grid[b[0]][b[1]])
	var blank_copy: Array = []
	for b in blanks:
		blank_copy.append(b.duplicate())
	return {"difficulty": d, "seed": seed_value, "n": n, "max": int(sp["max"]), "ops": sol["ops"],
		"cells": cells, "solution": solution, "blanks": blank_copy, "tray": tray}


static func _zero_grid(n: int) -> Array:
	var g: Array = []
	for r in n:
		var row: Array = []
		row.resize(n)
		row.fill(0)
		g.append(row)
	return g


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
