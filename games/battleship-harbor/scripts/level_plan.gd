extends RefCounted
## Idea tags for Battleship Harbor boards (the level plan, checked by tests/test_level_plan.gd).
## An idea is a feature a board shows, read from its row totals, column totals and clues
## only. Mirrors ideas_in() in tools/levelgen/battleship-harbor.py: keep the two in step.

const CORNERS := [0, 4, 20, 24]
const CENTRE := 12

const IDEA_NAMES := {
	"water_given": "a shown water square", # z4: not ui
	"ship_inner": "a shown ship square away from the edge", # z4: not ui
	"line_done": "a shown ship in a row or column whose total is one", # z4: not ui
	"water_corner": "a shown water square in a corner", # z4: not ui
	"ship_corner": "a shown ship square in a corner", # z4: not ui
	"ship_edge": "a shown ship square on the outer edge, not a corner", # z4: not ui
	"water_centre": "a shown water square in the centre", # z4: not ui
	"ship_centre": "a shown ship square in the centre", # z4: not ui
	"line4_row": "a row whose ship total is four", # z4: not ui
	"line4_col": "a column whose ship total is four", # z4: not ui
	"adjacent_water": "two shown water squares touching side by side", # z4: not ui
	"adjacent_ship": "two shown ship squares touching side by side", # z4: not ui
	"mixed_touch": "a shown ship touching a shown water square side by side", # z4: not ui
	"mixed_diag": "a shown ship and a shown water square touching only diagonally", # z4: not ui
}


## Idea tags used by a board, as an Array of Strings (no duplicates).
static func ideas_in(level: Dictionary) -> Array:
	var rows: Array = level["rows"]
	var cols: Array = level["cols"]
	var ship: Dictionary = {}
	var water: Dictionary = {}
	for pair in level["clues"]:
		if int(pair[1]) == 1:
			ship[int(pair[0])] = true
		else:
			water[int(pair[0])] = true
	var out: Dictionary = {}
	if not water.is_empty():
		out["water_given"] = true
	for i in range(5):
		if int(rows[i]) == 4:
			out["line4_row"] = true
		if int(cols[i]) == 4:
			out["line4_col"] = true
	for p in water.keys():
		if CORNERS.has(p):
			out["water_corner"] = true
		if p == CENTRE:
			out["water_centre"] = true
	for p in ship.keys():
		if int(rows[int(p / 5)]) == 1 or int(cols[p % 5]) == 1:
			out["line_done"] = true
		if CORNERS.has(p):
			out["ship_corner"] = true
		elif _on_edge(p):
			out["ship_edge"] = true
		else:
			out["ship_inner"] = true
		if p == CENTRE:
			out["ship_centre"] = true
	for p in range(25):
		var r: int = int(p / 5)
		var c: int = p % 5
		if c < 4:
			_side(out, ship, water, p, p + 1)
		if r < 4:
			_side(out, ship, water, p, p + 5)
		if r < 4 and c < 4:
			_diag(out, ship, water, p, p + 6)
		if r < 4 and c > 0:
			_diag(out, ship, water, p, p + 4)
	return out.keys()


static func _side(out: Dictionary, ship: Dictionary, water: Dictionary, p: int, q: int) -> void:
	if water.has(p) and water.has(q):
		out["adjacent_water"] = true
	if ship.has(p) and ship.has(q):
		out["adjacent_ship"] = true
	if (ship.has(p) and water.has(q)) or (water.has(p) and ship.has(q)):
		out["mixed_touch"] = true


static func _diag(out: Dictionary, ship: Dictionary, water: Dictionary, p: int, q: int) -> void:
	if (ship.has(p) and water.has(q)) or (water.has(p) and ship.has(q)):
		out["mixed_diag"] = true


static func _on_edge(p: int) -> bool:
	var r: int = int(p / 5)
	var c: int = p % 5
	return r == 0 or r == 4 or c == 0 or c == 4
