extends RefCounted
## Ledger hints: one reasoned step at a time. Static and pure, no nodes.
## Order: return a wrong number to the tray, then name a line with one gap that the
## tray forces, then write the answer for the first empty square and say which row.
const R = preload("res://scripts/rules.gd")


## The next helpful step for this board, or {} when every blank already holds the
## right number. assign[b] is the tray index written in blank b, or -1.
## Result: {kind: "fix"|"line"|"answer", blank, tile (-1 to return it), value, eq
## (index into R.equations, -1 for fix), reason}.
static func next_step(p: Dictionary, assign: Array) -> Dictionary:
	var sol: Array = p["solution"]
	var blanks: Array = p["blanks"]
	var tray: Array = p["tray"]
	var n: int = p["n"]

	for b in blanks.size():
		var a: int = int(assign[b])
		if a < 0:
			continue
		var cell: Array = blanks[b]
		if int(tray[a]) == int(sol[cell[0]][cell[1]]):
			continue
		var wrong: int = int(tray[a])
		var reason := "The %d in row %d across doesn't belong there. It's back in the tray." % [wrong, int(cell[0]) / 2 + 1]
		return _step("fix", b, -1, wrong, -1, reason)

	var empty_any := false
	for b in blanks.size():
		if int(assign[b]) < 0:
			empty_any = true
	if not empty_any:
		return {}

	var index := {}
	for b in blanks.size():
		var cell: Array = blanks[b]
		index[int(cell[0]) * n + int(cell[1])] = b

	var eqs := R.equations(p)
	for e in eqs.size():
		var step := _line_step(p, assign, index, eqs[e], e)
		if not step.is_empty():
			return step

	for b in blanks.size():
		if int(assign[b]) >= 0:
			continue
		var cell_a: Array = blanks[b]
		var want: int = int(sol[cell_a[0]][cell_a[1]])
		var tile := _free_tile(tray, assign, want)
		if tile < 0:
			continue
		var reason_a := "Row %d across: this square is %d." % [int(cell_a[0]) / 2 + 1, want]
		return _step("answer", b, tile, want, int(cell_a[0]) / 2, reason_a)
	return {}


## A line with exactly one empty square whose only balancing tray value is forced.
static func _line_step(p: Dictionary, assign: Array, index: Dictionary, eq: Dictionary, e: int) -> Dictionary:
	var n: int = p["n"]
	var empties: Array = []
	var empty_cell: Array = []
	for cell in eq["cells"]:
		var b: int = int(index.get(int(cell[0]) * n + int(cell[1]), -1))
		if b >= 0 and int(assign[b]) < 0:
			empties.append(b)
			empty_cell = cell
	if empties.size() != 1:
		return {}

	var grid := _written_grid(p, assign)
	var used := _used_tiles(assign)
	var tray: Array = p["tray"]
	var values: Array = []
	for t in tray.size():
		if not used.has(t) and not values.has(int(tray[t])):
			values.append(int(tray[t]))
	var fits: Array = []
	for v in values:
		grid[empty_cell[0]][empty_cell[1]] = v
		if R.equation_state(p, grid, eq) == "ok":
			fits.append(v)
	if fits.size() != 1:
		return {}
	var forced: int = fits[0]
	var tile := _free_tile(tray, assign, forced)
	if tile < 0:
		return {}
	var number := int(eq["line"]) / 2 + 1
	var reason: String
	if eq["axis"] == "row":
		reason = "Row %d across has one gap. Only %d from the tray makes it balance." % [number, forced]
	else:
		reason = "Column %d down has one gap. Only %d from the tray makes it balance." % [number, forced]
	return _step("line", int(empties[0]), tile, forced, e, reason)


## Current numbers: givens plus every written tile (zero where empty).
static func _written_grid(p: Dictionary, assign: Array) -> Array:
	var grid: Array = (p["cells"] as Array).duplicate(true)
	var blanks: Array = p["blanks"]
	var tray: Array = p["tray"]
	for b in blanks.size():
		if int(assign[b]) >= 0:
			var cell: Array = blanks[b]
			grid[cell[0]][cell[1]] = int(tray[assign[b]])
	return grid


static func _used_tiles(assign: Array) -> Dictionary:
	var used := {}
	for a in assign:
		if int(a) >= 0:
			used[int(a)] = true
	return used


## Lowest tray index holding value v that no blank uses, or -1.
static func _free_tile(tray: Array, assign: Array, v: int) -> int:
	var used := _used_tiles(assign)
	for t in tray.size():
		if int(tray[t]) == v and not used.has(t):
			return t
	return -1


static func _step(kind: String, blank: int, tile: int, value: int, eq: int, reason: String) -> Dictionary:
	return {"kind": kind, "blank": blank, "tile": tile, "value": value, "eq": eq, "reason": reason}
