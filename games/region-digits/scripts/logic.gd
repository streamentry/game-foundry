extends RefCounted
## The deductions of Region Digits, each with a name, so a hint can say why. Every shipped panel
## falls to these alone (tests/test_boards.gd); nothing here tries a digit to see what happens.
##
## Singles:  "only_digit"  one digit is left for a square
##           "only_place"  one square is left for a digit in its piece
## Clearings: "touch"      every place left for a digit in one piece touches a square outside it
##            "pair"       two squares of a piece share the same two digits
##
## A panel is the dictionary shelf.gd makes: w, h, regions, pieces, sizes, touch, peers, solution.

const ALL := [1, 2, 4, 8, 16]


static func bit(digit: int) -> int:
	return 1 << (digit - 1)


static func digits_of(mask: int) -> Array:
	var out: Array = []
	for d in range(1, 6):
		if mask & bit(d):
			out.append(d)
	return out


static func count_bits(mask: int) -> int:
	return digits_of(mask).size()


## What each empty square could hold by the two rules alone; 0 for a filled square.
static func candidates(panel: Dictionary, values: Array) -> Array:
	var out: Array = []
	for i in values.size():
		if int(values[i]) > 0:
			out.append(0)
			continue
		var mask := (1 << int(panel["sizes"][i])) - 1
		for j in panel["peers"][i]:
			if int(values[j]) > 0:
				mask &= ~bit(int(values[j]))
		out.append(mask)
	return out


## The next square that can be settled, or {} when nothing follows:
## {cell, digit, kind, before}: `before` lists only the clearings this step really needs.
static func next_step(panel: Dictionary, values: Array) -> Dictionary:
	var marks := candidates(panel, values)
	var before: Array = []
	for guard in 200:
		var steps := _singles(panel, values, marks)
		if not steps.is_empty():
			return _shortest(panel, values, before, steps)
		var clearing := _touch(panel, values, marks)
		if clearing.is_empty():
			clearing = _pair(panel, marks)
		if clearing.is_empty():
			return {}
		_clear(marks, clearing)
		before.append(clearing)
	return {}


static func _singles(panel: Dictionary, values: Array, marks: Array) -> Array:
	var out: Array = []
	for i in marks.size():
		if int(values[i]) == 0 and count_bits(marks[i]) == 1:
			out.append({"cell": i, "digit": digits_of(marks[i])[0], "kind": "only_digit"})
	for piece in panel["pieces"]:
		for d in range(1, piece.size() + 1):
			var places := _places(piece, marks, d)
			if places.size() == 1:
				out.append({"cell": places[0], "digit": d, "kind": "only_place"})
	return out


## Of all that can be settled now, the step with the fewest clearings to explain.
static func _shortest(panel: Dictionary, values: Array, before: Array, steps: Array) -> Dictionary:
	for step in steps:
		step["before"] = _needed(panel, values, before, step)
		if step["before"].is_empty():
			return step
	steps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["before"].size() < b["before"].size())
	return steps[0]


## Filled squares that rule digits out directly: with the clearings before it, the whole proof.
static func filled_proof(panel: Dictionary, values: Array, step: Dictionary) -> Array:
	var out: Array = []
	var look: Array = []  # [square, digit that cannot go there]
	if step["kind"] == "only_digit":
		for d in range(1, int(panel["sizes"][step["cell"]]) + 1):
			if d != step["digit"]:
				look.append([step["cell"], d])
	elif step["kind"] == "only_place":
		for i in panel["pieces"][panel["regions"][step["cell"]]]:
			if i != step["cell"] and int(values[i]) == 0:
				look.append([i, step["digit"]])
	for pair in look:
		for j in panel["peers"][pair[0]]:
			if int(values[j]) == pair[1]:
				if not out.has(j):
					out.append(j)
				break
	return out


static func _places(piece: Array, marks: Array, d: int) -> Array:
	return piece.filter(func(i: int) -> bool: return (int(marks[i]) & bit(d)) != 0)


static func _touch(panel: Dictionary, _values: Array, marks: Array) -> Dictionary:
	for piece in panel["pieces"]:
		for d in range(1, piece.size() + 1):
			var places := _places(piece, marks, d)
			if places.is_empty():
				continue
			var hit: Array = []
			for i in panel["touch"][places[0]]:
				if not piece.has(i) and (int(marks[i]) & bit(d)) and _touches_all(panel, i, places):
					hit.append(i)
			if not hit.is_empty():
				return {"kind": "touch", "mask": bit(d), "cause": places, "hit": hit, "piece": piece}
	return {}


static func _touches_all(panel: Dictionary, i: int, places: Array) -> bool:
	for p in places:
		if not panel["touch"][i].has(p):
			return false
	return true


static func _pair(panel: Dictionary, marks: Array) -> Dictionary:
	for piece in panel["pieces"]:
		for a in piece:
			if count_bits(marks[a]) != 2:
				continue
			for b in piece:
				if b <= a or marks[b] != marks[a]:
					continue
				var hit: Array = []
				for i in panel["peers"][a]:
					if i != b and panel["peers"][b].has(i) and (int(marks[i]) & int(marks[a])):
						hit.append(i)
				if not hit.is_empty():
					return {"kind": "pair", "mask": marks[a], "cause": [a, b], "hit": hit, "piece": piece}
	return {}


static func _clear(marks: Array, clearing: Dictionary) -> void:
	for i in clearing["hit"]:
		marks[i] = int(marks[i]) & ~int(clearing["mask"])


## True while the clearing still follows from these marks.
static func _follows(clearing: Dictionary, marks: Array) -> bool:
	if clearing["kind"] == "pair":
		var c: Array = clearing["cause"]
		return marks[c[0]] == clearing["mask"] and marks[c[1]] == clearing["mask"]
	for i in clearing["piece"]:
		if (int(marks[i]) & int(clearing["mask"])) and not clearing["cause"].has(i):
			return false
	return true


## Leaves out every clearing the step does not depend on, so the reason stays short.
static func _needed(panel: Dictionary, values: Array, before: Array, step: Dictionary) -> Array:
	var kept := before.duplicate()
	for k in range(before.size() - 1, -1, -1):
		var trial := kept.duplicate()
		trial.erase(before[k])
		if _reaches(panel, values, trial, step):
			kept = trial
	return kept


static func _reaches(panel: Dictionary, values: Array, clearings: Array, step: Dictionary) -> bool:
	var marks := candidates(panel, values)
	for c in clearings:
		if not _follows(c, marks):
			return false
		_clear(marks, c)
	if step["kind"] == "only_digit":
		return marks[step["cell"]] == bit(step["digit"])
	for piece in panel["pieces"]:
		if piece.has(step["cell"]):
			return _places(piece, marks, step["digit"]) == [step["cell"]]
	return false
