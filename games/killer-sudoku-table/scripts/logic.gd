extends RefCounted
## The human-style solver behind hints and difficulty grades. It never guesses: each step
## is a deduction a person can follow, from the digits placed so far.
##   tier 0  cage sum (last open cell of a cage) and naked singles
##   tier 1  hidden singles (row, column, box) and cage combinations (a digit the cage must hold)
##   tier 2  the 45 rule (a row, column or box adds to 45, so cages that stick in or out by
##           one cell give that cell) and locked cages (a cage inside one row, column or box
##           rules out the digits it must hold from the rest of that row, column or box)
## A step is {"cell", "digit", "kind", "tier", "marks": [cells], "text": one plain sentence}.

const R = preload("res://scripts/rules.gd")
const S = preload("res://scripts/solver.gd")
const I18n = preload("res://scripts/i18n.gd")

const TIER_NAMES := ["singles and cage sums", "hidden singles and cage combinations", "the 45 rule and locked cages"]


## Candidate masks per cell from the placed digits (0 for filled cells).
static func candidates(p: Dictionary, vals: Array) -> PackedInt32Array:
	var st := _state(p, vals)
	return _cands(p, vals, st)


static func _state(p: Dictionary, vals: Array) -> Dictionary:
	var n := R.cage_count(p)
	var used := PackedInt32Array()
	var rem := PackedInt32Array()
	var cnt := PackedInt32Array()
	used.resize(n)
	rem.resize(n)
	cnt.resize(n)
	for k in n:
		rem[k] = int(p["sums"][k])
	var rowm := PackedInt32Array()
	var colm := PackedInt32Array()
	var boxm := PackedInt32Array()
	rowm.resize(9)
	colm.resize(9)
	boxm.resize(9)
	var cage: Array = p["cage"]
	for i in R.CELLS:
		var k := int(cage[i])
		var d := int(vals[i])
		if d == 0:
			cnt[k] += 1
			continue
		var b := 1 << (d - 1)
		used[k] |= b
		rem[k] -= d
		rowm[i / 9] |= b
		colm[i % 9] |= b
		boxm[R.box(i)] |= b
	return {"used": used, "rem": rem, "cnt": cnt, "row": rowm, "col": colm, "box": boxm}


static func _cands(p: Dictionary, vals: Array, st: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(R.CELLS)
	var cage: Array = p["cage"]
	for i in R.CELLS:
		if int(vals[i]) != 0:
			continue
		var k := int(cage[i])
		var sud: int = ~(st["row"][i / 9] | st["col"][i % 9] | st["box"][R.box(i)]) & 511
		out[i] = sud & S.feasible(st["cnt"][k], st["rem"][k], st["used"][k])
	return out


## The next deduction the player could make, or {} when the board is full or no
## deduction up to `max_tier` exists.
static func step(p: Dictionary, vals: Array, max_tier: int = 2) -> Dictionary:
	var st := _state(p, vals)
	var cand := _cands(p, vals, st)
	var cells := R.cage_cells(p)
	var found := _cage_sum(p, vals, st, cells)
	if found.is_empty():
		found = _naked(p, vals, st, cand, cells)
	if found.is_empty() and max_tier >= 1:
		found = _hidden(p, vals, st, cand)
		if found.is_empty():
			found = _cage_required(p, vals, st, cand, cells)
	if found.is_empty() and max_tier >= 2:
		found = _forty_five(p, vals, cells)
		if found.is_empty():
			found = _locked(p, vals, st, cand, cells)
	return found


static func _make(cell: int, digit: int, kind: String, tier: int, marks: Array, text: String) -> Dictionary:
	return {"cell": cell, "digit": digit, "kind": kind, "tier": tier, "marks": marks, "text": text}


static func _cage_sum(p: Dictionary, vals: Array, st: Dictionary, cells: Array) -> Dictionary:
	for k in cells.size():
		if st["cnt"][k] != 1:
			continue
		var d: int = st["rem"][k]
		if d < 1 or d > 9:
			continue
		for c in cells[k]:
			if int(vals[c]) == 0:
				var total: int = p["sums"][k]
				if (cells[k] as Array).size() == 1:
					return _make(c, d, "cage_sum", 0, cells[k], I18n.t("This group is a single square, so its total is the number: %d.") % d)
				return _make(c, d, "cage_sum", 0, cells[k],
					I18n.t("This cage totals %d and the other cells add to %d, so this cell is %d.") % [total, total - d, d])
	return {}


static func _naked(p: Dictionary, vals: Array, st: Dictionary, cand: PackedInt32Array, cells: Array) -> Dictionary:
	for i in R.CELLS:
		if int(vals[i]) != 0 or R.pop(cand[i]) != 1:
			continue
		var d := int(R.digits_of(cand[i])[0])
		var sud: int = ~(st["row"][i / 9] | st["col"][i % 9] | st["box"][R.box(i)]) & 511
		if R.pop(sud) == 1:
			return _make(i, d, "naked", 0, [], I18n.t("Its row, column and box already hold every number except %d.") % d)
		var k := int(p["cage"][i])
		return _make(i, d, "naked_cage", 0, cells[k],
			I18n.t("The cage total %d, with its row, column and box, leaves only %d here.") % [int(p["sums"][k]), d])
	return {}


static func _hidden(_p: Dictionary, vals: Array, st: Dictionary, cand: PackedInt32Array) -> Dictionary:
	var us := R.units()
	for u in us.size():
		var mask := 0
		if u < 9:
			mask = st["row"][u]
		elif u < 18:
			mask = st["col"][u - 9]
		else:
			mask = st["box"][u - 18]
		for d in range(1, 10):
			var b := 1 << (d - 1)
			if mask & b:
				continue
			var spot := -1
			var n := 0
			for c in us[u]:
				if int(vals[c]) == 0 and cand[c] & b:
					n += 1
					spot = c
			if n == 1:
				return _make(spot, d, "hidden", 1, us[u],
					I18n.t("In this %s, %d has no other place to go.") % [R.unit_name(u), d])
	return {}


static func _cage_required(p: Dictionary, vals: Array, st: Dictionary, cand: PackedInt32Array, cells: Array) -> Dictionary:
	for k in cells.size():
		var cnt: int = st["cnt"][k]
		if cnt < 2:
			continue
		var req := S.required(cnt, st["rem"][k], st["used"][k])
		for d in range(1, 10):
			var b := 1 << (d - 1)
			if not (req & b):
				continue
			var spot := -1
			var n := 0
			for c in cells[k]:
				if int(vals[c]) == 0 and cand[c] & b:
					n += 1
					spot = c
			if n == 1:
				var total: int = p["sums"][k]
				return _make(spot, d, "cage_required", 1, cells[k],
					I18n.t("This cage totals %d, so it must hold a %d, and only this cell can.") % [total, d])
	return {}


static func _forty_five(p: Dictionary, vals: Array, cells: Array) -> Dictionary:
	var us := R.units()
	var cage: Array = p["cage"]
	for u in us.size():
		var in_u := {}
		for c in us[u]:
			in_u[c] = true
		var inside_sum := 0
		var inside_cells := {}
		var touch_sum := 0
		var touch_cells: Array = []
		for k in cells.size():
			var hits := 0
			for c in cells[k]:
				if in_u.has(c):
					hits += 1
			if hits == 0:
				continue
			touch_sum += int(p["sums"][k])
			touch_cells.append_array(cells[k])
			if hits == (cells[k] as Array).size():
				inside_sum += int(p["sums"][k])
				for c in cells[k]:
					inside_cells[c] = true
		# Innie: cells of the unit outside every whole cage.
		var open: Array = []
		var known := 0
		for c in us[u]:
			if inside_cells.has(c):
				continue
			if int(vals[c]) == 0:
				open.append(c)
			else:
				known += int(vals[c])
		if open.size() == 1:
			var d: int = 45 - inside_sum - known
			if d >= 1 and d <= 9:
				return _make(open[0], d, "innie", 2, us[u],
					I18n.t("The cages inside this %s add up to %d, so its last cell is %d.") % [R.unit_name(u), inside_sum, d])
		# Outie: cells of the touching cages that lie outside the unit.
		open = []
		known = 0
		for c in touch_cells:
			if in_u.has(c):
				continue
			if int(vals[c]) == 0:
				open.append(c)
			else:
				known += int(vals[c])
		if open.size() == 1:
			var d2: int = touch_sum - 45 - known
			if d2 >= 1 and d2 <= 9:
				var marks: Array = us[u].duplicate()
				marks.append(open[0])
				return _make(open[0], d2, "outie", 2, marks,
					I18n.t("The cages over this %s stick out by one cell, which must be %d.") % [R.unit_name(u), d2])
	return {}

## Locked cages: a cage whose open cells all lie in one unit must hold its required digits
## there, so no other cell of the unit can. Finds a single that appears only after that.
static func _locked(p: Dictionary, vals: Array, st: Dictionary, cand: PackedInt32Array, cells: Array) -> Dictionary:
	var us := R.units()
	var recs: Array = []
	for k in cells.size():
		var cnt: int = st["cnt"][k]
		if cnt < 1:
			continue
		var empties: Array = []
		for c in cells[k]:
			if int(vals[c]) == 0:
				empties.append(c)
		var req := S.required(cnt, st["rem"][k], st["used"][k])
		if req == 0:
			continue
		var shared := [R.row(empties[0]), 9 + R.col(empties[0]), 18 + R.box(empties[0])]
		for c in empties:
			var here := [R.row(c), 9 + R.col(c), 18 + R.box(c)]
			for j in 3:
				if shared[j] != here[j]:
					shared[j] = -1
		for u in shared:
			if u >= 0:
				recs.append({"u": u, "k": k, "req": req, "empties": empties})
	if recs.is_empty():
		return {}
	var cand2 := cand.duplicate()
	for r in recs:
		for c in us[r["u"]]:
			if int(vals[c]) == 0 and not (r["empties"] as Array).has(c):
				cand2[c] &= ~int(r["req"])
	for i in R.CELLS:
		if int(vals[i]) != 0 or R.pop(cand2[i]) != 1 or R.pop(cand[i]) == 1:
			continue
		var d := int(R.digits_of(cand2[i])[0])
		for r in recs:
			if (us[r["u"]] as Array).has(i) and (cand[i] & int(r["req"])) != 0:
				return _locked_step(p, i, d, r, cells)
	for u in us.size():
		for d in range(1, 10):
			var b := 1 << (d - 1)
			var spot := -1
			var n := 0
			var placed := false
			for c in us[u]:
				if int(vals[c]) == d:
					placed = true
				if int(vals[c]) == 0 and cand2[c] & b:
					n += 1
					spot = c
			if placed or n != 1:
				continue
			var n_before := 0
			for c in us[u]:
				if int(vals[c]) == 0 and cand[c] & b:
					n_before += 1
			if n_before < 2:
				continue
			for r in recs:
				if int(r["req"]) & b and (us[r["u"]] as Array).has(spot) and r["u"] == u:
					return _locked_step(p, spot, d, r, cells)
	return {}


static func _locked_step(p: Dictionary, cell: int, digit: int, rec: Dictionary, cells: Array) -> Dictionary:
	var req := digits_text(int(rec["req"]))
	var text := I18n.t("The lit cage, total %d, sits in this %s and must hold %s, so %d is left here.") % [
		int(p["sums"][int(rec["k"])]), R.unit_name(int(rec["u"])), req, digit]
	var marks: Array = (cells[int(rec["k"])] as Array).duplicate()
	return _make(cell, digit, "locked", 2, marks, text)


static func digits_text(mask: int) -> String:
	var ds := R.digits_of(mask)
	if ds.size() == 1:
		return I18n.t("a %d") % ds[0]
	# A list reads "1, 2 and 3": each join is a whole-phrase key with placeholders.
	var head := str(ds[0])
	for i in range(1, ds.size() - 1):
		head = I18n.t("%s, %d") % [head, ds[i]]
	return I18n.t("%s and %d") % [head, ds[ds.size() - 1]]



## Lowest tier that solves the whole board by logic alone, or -1 when even tier 2 stalls.
static func grade(p: Dictionary) -> int:
	for t in 3:
		if solvable(p, t):
			return t
	return -1


static func solvable(p: Dictionary, max_tier: int) -> bool:
	var vals: Array = []
	vals.resize(R.CELLS)
	vals.fill(0)
	for _n in R.CELLS:
		var s := step(p, vals, max_tier)
		if s.is_empty():
			return false
		vals[s["cell"]] = s["digit"]
	return true


## Number of steps of each tier a full tier-limited solve takes: [t0, t1, t2], or [] if it stalls.
static func profile(p: Dictionary) -> Array:
	var vals: Array = []
	vals.resize(R.CELLS)
	vals.fill(0)
	var out := [0, 0, 0]
	for _n in R.CELLS:
		var s := step(p, vals, 2)
		if s.is_empty():
			return []
		out[int(s["tier"])] += 1
		vals[s["cell"]] = s["digit"]
	return out
