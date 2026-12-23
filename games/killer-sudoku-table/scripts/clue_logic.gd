extends RefCounted
## Hints and difficulty for the Dots and Operators modes. It never guesses. From the numbers on
## the board it works out what each square can hold, in three steps a person can follow:
##   base  its row, column and box
##   near  base, plus the placed numbers beside it (dots) or in its cage (operators)
##   deep  near, plus what the empty squares beside it, or in its cage, can still hold
## tier 0: one number left in "near".  tier 1: one place left in a row, column or box, by "near".
## tier 2: the same two, by "deep".
## A step has the same shape as logic.gd's: {cell, digit, kind, tier, marks, text}.

const R = preload("res://scripts/rules.gd")
const C = preload("res://scripts/clues.gd")
const I18n = preload("res://scripts/i18n.gd")


static func base_of(vals: Array) -> PackedInt32Array:
	var rowm := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
	var colm := rowm.duplicate()
	var boxm := rowm.duplicate()
	for i in R.CELLS:
		var d := int(vals[i])
		if d != 0:
			var b := 1 << (d - 1)
			rowm[i / 9] |= b
			colm[i % 9] |= b
			boxm[R.box(i)] |= b
	var out := PackedInt32Array()
	out.resize(R.CELLS)
	for i in R.CELLS:
		if int(vals[i]) == 0:
			out[i] = ~(rowm[i / 9] | colm[i % 9] | boxm[R.box(i)]) & 511
	return out


static func near_of(p: Dictionary, vals: Array, base: PackedInt32Array, cells: Array) -> PackedInt32Array:
	var out := base.duplicate()
	if p["mode"] == "dots":
		for i in R.CELLS:
			if int(vals[i]) != 0:
				continue
			for link in p["links"][i]:
				var d := int(vals[link[0]])
				if d != 0:
					out[i] &= C.partners(link[1], 1 << (d - 1))
		return out
	for k in cells.size():
		var used := _used(cells[k], vals)
		var allow := 0
		for m in C.sets_for(p["ops"][k], int(p["sums"][k]), cells[k].size()):
			if m & used == used:
				allow |= m & ~used
		for c in cells[k]:
			if int(vals[c]) == 0:
				out[c] &= allow
	return out


static func deep_of(p: Dictionary, vals: Array, near: PackedInt32Array, cells: Array) -> PackedInt32Array:
	var out := near.duplicate()
	if p["mode"] == "dots":
		for i in R.CELLS:
			if int(vals[i]) != 0:
				continue
			for link in p["links"][i]:
				if int(vals[link[0]]) == 0:
					out[i] &= C.partners(link[1], near[link[0]])
		return out
	for k in cells.size():
		var open: Array = cells[k].filter(func(c: int) -> bool: return int(vals[c]) == 0)
		if open.size() < 2:
			continue
		var used := _used(cells[k], vals)
		var got := PackedInt32Array()
		got.resize(open.size())
		for m in C.sets_for(p["ops"][k], int(p["sums"][k]), cells[k].size()):
			if m & used == used:
				_assign(open, near, 0, m & ~used, got)
		for j in open.size():
			out[open[j]] = got[j]
	return out


## Marks in `got` every digit each open square takes in some full placing of `left`.
static func _assign(open: Array, cand: PackedInt32Array, j: int, left: int, got: PackedInt32Array) -> bool:
	if j == open.size():
		return true
	var any := false
	var fit: int = left & cand[open[j]]
	while fit != 0:
		var b := fit & -fit
		fit &= ~b
		# Rows, columns and boxes are already covered: a cage never repeats a digit.
		if _assign(open, cand, j + 1, left & ~b, got):
			got[j] |= b
			any = true
	return any


static func _used(group: Array, vals: Array) -> int:
	var used := 0
	for c in group:
		if int(vals[c]) != 0:
			used |= 1 << (int(vals[c]) - 1)
	return used


static func candidates(p: Dictionary, vals: Array) -> PackedInt32Array:
	return near_of(p, vals, base_of(vals), R.cage_cells(p))


static func step(p: Dictionary, vals: Array, max_tier: int = 2) -> Dictionary:
	var cells := R.cage_cells(p)
	var base := base_of(vals)
	var near := near_of(p, vals, base, cells)
	for i in R.CELLS:
		if int(vals[i]) == 0 and R.pop(near[i]) == 1:
			return _naked(p, vals, i, R.digits_of(near[i])[0], base, cells)
	if max_tier < 1:
		return {}
	var h := _hidden(vals, near)
	if not h.is_empty():
		return _hidden_step(p, h, base, vals, 1)
	if max_tier < 2:
		return {}
	var deep := deep_of(p, vals, near, cells)
	for i in R.CELLS:
		if int(vals[i]) == 0 and R.pop(deep[i]) == 1:
			var d: int = R.digits_of(deep[i])[0]
			if p["mode"] == "dots":
				return _make(i, d, "dots_deep", 2, p["links"][i].map(func(l: Array) -> int: return l[0]),
					I18n.t("Think what fits in the squares beside it. With the dots and gaps, only %d works here.") % d)
			var k := int(p["cage"][i])
			return _make(i, d, "ops_deep", 2, cells[k],
				I18n.t("Think what fits in the other squares of cage %s. Only %d works here.") % [_cage(p, k), d])
	h = _hidden(vals, deep)
	return {} if h.is_empty() else _hidden_step(p, h, base, vals, 2)


static func _make(cell: int, digit: int, kind: String, tier: int, marks: Array, text: String) -> Dictionary:
	return {"cell": cell, "digit": digit, "kind": kind, "tier": tier, "marks": marks, "text": text}


static func _cage(p: Dictionary, k: int) -> String:
	return C.cage_text(p["ops"][k], int(p["sums"][k]))


static func _naked(p: Dictionary, vals: Array, i: int, d: int, base: PackedInt32Array, cells: Array) -> Dictionary:
	if R.pop(base[i]) == 1:
		return _make(i, d, "naked", 0, [], I18n.t("Its row, column and box already hold every number except %d.") % d)
	if p["mode"] == "dots":
		var filled: Array = []
		for link in p["links"][i]:
			if int(vals[link[0]]) != 0:
				filled.append(link[0])
		return _make(i, d, "dots_near", 0, filled,
			I18n.t("Its row, column and box, with the dots and gaps beside it, leave only %d.") % d)
	var k := int(p["cage"][i])
	if cells[k].size() == 1:
		return _make(i, d, "cage_single", 0, cells[k], I18n.t("This group is a single square, so its total is the number: %d.") % d)
	return _make(i, d, "ops_near", 0, cells[k],
		I18n.t("Cage %s, with its row, column and box, leaves only %d here.") % [_cage(p, k), d])


## [cell, digit, unit] of the first digit with one place left in a unit, or [].
static func _hidden(vals: Array, cand: PackedInt32Array) -> Array:
	var us := R.units()
	for u in us.size():
		var once := 0
		var twice := 0
		for c in us[u]:
			var m := cand[c]
			twice |= once & m
			once |= m
		once &= ~twice
		if once == 0:
			continue
		for c in us[u]:
			if int(vals[c]) == 0 and cand[c] & once:
				return [c, R.digits_of(cand[c] & once)[0], u]
	return []


static func _hidden_step(p: Dictionary, h: Array, base: PackedInt32Array, vals: Array, tier: int) -> Dictionary:
	var u: int = h[2]
	var d: int = h[1]
	var places := 0
	for c in R.units()[u]:
		if int(vals[c]) == 0 and base[c] & R.bit(d):
			places += 1
	if places == 1:
		return _make(h[0], d, "hidden", tier, R.units()[u], I18n.t("In this %s, %d has no other place to go.") % [R.unit_name(u), d])
	if p["mode"] == "dots":
		# Borders that lead out of the row, column or box can matter too, so the text says "around".
		return _make(h[0], d, "hidden_clue", tier, R.units()[u],
			I18n.t("Look at the dots and gaps around the lit squares. Only one lit square can hold %d.") % d)
	return _make(h[0], d, "hidden_clue", tier, R.units()[u],
		I18n.t("The cages in this %s leave only one place for %d.") % [R.unit_name(u), d])


## Fills everything logic can reach, many squares at a time. More numbers never remove a
## deduction, so this ends full exactly when step() by step() does; it is much faster.
static func closure(p: Dictionary, start: Array, max_tier: int) -> Array:
	var vals := start.duplicate()
	var cells := R.cage_cells(p)
	while true:
		var near := near_of(p, vals, base_of(vals), cells)
		var placed := _fill_round(vals, near, max_tier >= 1)
		if not placed and max_tier >= 2:
			placed = _fill_round(vals, deep_of(p, vals, near, cells), true)
		if not placed:
			return vals
	return vals


static func _fill_round(vals: Array, cand: PackedInt32Array, hidden: bool) -> bool:
	var found := {}
	for i in R.CELLS:
		if int(vals[i]) == 0 and R.pop(cand[i]) == 1:
			found[i] = R.digits_of(cand[i])[0]
	if hidden:
		for u in R.units():
			var once := 0
			var twice := 0
			for c in u:
				twice |= once & cand[c]
				once |= cand[c]
			once &= ~twice
			if once != 0:
				for c in u:
					if cand[c] & once:
						found[c] = R.digits_of(cand[c] & once)[0]
	for i in found:
		vals[i] = found[i]
	return not found.is_empty()


## Steps of each tier in a full solve: [t0, t1, t2], or [] when logic alone cannot finish.
static func profile(p: Dictionary) -> Array:
	var vals := C.start_values(p)
	var out := [0, 0, 0]
	while not R.is_full(vals):
		var s := step(p, vals, 2)
		if s.is_empty():
			return []
		out[s["tier"]] += 1
		vals[s["cell"]] = s["digit"]
	return out
