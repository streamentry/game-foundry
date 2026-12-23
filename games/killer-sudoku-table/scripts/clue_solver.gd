extends RefCounted
## Counts the answers of a Dots or Operators board by exhaustive search, to prove there is one.

const R = preload("res://scripts/rules.gd")
const C = preload("res://scripts/clues.gd")
const CL = preload("res://scripts/clue_logic.gd")

var aborted := false
var nodes := 0
var _limit := 2
var _budget := 0
var _found: Array = []
var _p: Dictionary = {}
var _cells: Array = []


func solve(p: Dictionary, limit: int = 2, budget: int = 20000) -> Array:
	_p = p
	_cells = R.cage_cells(p)
	_limit = limit
	_budget = budget
	_found = []
	nodes = 0
	aborted = false
	_search(C.start_values(p))
	return _found


func _search(start: Array) -> void:
	nodes += 1
	if nodes > _budget:
		aborted = true
		return
	var vals := start.duplicate()
	var cand := PackedInt32Array()
	while true:
		cand = CL.deep_of(_p, vals, CL.near_of(_p, vals, CL.base_of(vals), _cells), _cells)
		var singles: Array = []
		for i in R.CELLS:
			if int(vals[i]) == 0:
				if cand[i] == 0:
					return
				if R.pop(cand[i]) == 1:
					singles.append(i)
		if singles.is_empty():
			break
		for i in singles:
			vals[i] = R.digits_of(cand[i])[0]
		if not C.conflicts(_p, vals).is_empty():
			return
	var best := -1
	var best_n := 10
	for i in R.CELLS:
		if int(vals[i]) == 0 and R.pop(cand[i]) < best_n:
			best_n = R.pop(cand[i])
			best = i
	if best < 0:
		if C.conflicts(_p, vals).is_empty():
			_found.append(vals)
		return
	for d in R.digits_of(cand[best]):
		var next := vals.duplicate()
		next[best] = d
		_search(next)
		if aborted or _found.size() >= _limit:
			return
