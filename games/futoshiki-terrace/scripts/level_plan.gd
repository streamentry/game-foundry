extends RefCounted
## Idea tags for one board, computed from the board's own givens and chevrons.
## Mirrors tools/levelgen/futoshiki-terrace.py (ideas_of); the schedule is checked in
## tests/test_level_plan.gd. Board index never enters the calculation.

const N: int = 4
const CORNERS: Array = [0, 3, 12, 15]
const INTERIOR: Array = [5, 6, 9, 10]

const IDEA_NAMES := {
	"chevron_h": "a horizontal chevron (a < or > sign between two cells in a row)",  # z4: not ui
	"chevron_v": "a vertical chevron (a < or > sign between two cells in a column)",  # z4: not ui
	"corner_given": "a fixed number in a corner square",  # z4: not ui
	"few_chevrons": "five or fewer chevrons on the board",  # z4: not ui
	"chain": "two chevrons in a chain (x < m < z, or x > m > z)",  # z4: not ui
	"more_givens": "three or more fixed numbers",  # z4: not ui
	"forced_end": "a chevron that forces a 1 or a 4 from a neighbouring fixed number",  # z4: not ui
	"no_givens": "no fixed numbers at all",  # z4: not ui
	"boxed_cell": "a middle square with a chevron on all four sides",  # z4: not ui
	"many_chevrons": "ten or more chevrons on the board",  # z4: not ui
}


## Sorted idea tags used by the board.
static func ideas_in(level: Dictionary) -> Array:
	var givens: Dictionary = {}
	for pair in level["givens"]:
		givens[int(pair[0])] = int(pair[1])
	var edges: Array = []  # [lo, hi] with lo < hi in value
	var raw: Array = []  # [a, b] cell pairs, a < b in index
	for condition in level["inequalities"]:
		var a: int = int(condition[0])
		var b: int = int(condition[1])
		var sign: String = str(condition[2])
		raw.append([a, b])
		edges.append([a, b] if sign == "<" else [b, a])

	var tags: Dictionary = {}
	if givens.is_empty():
		tags["no_givens"] = true
	if givens.size() >= 3:
		tags["more_givens"] = true
	for cell in givens:
		if CORNERS.has(cell):
			tags["corner_given"] = true
	for pair in raw:
		if pair[1] == pair[0] + 1:
			tags["chevron_h"] = true
		if pair[1] == pair[0] + N:
			tags["chevron_v"] = true
	if raw.size() <= 5:
		tags["few_chevrons"] = true
	if raw.size() >= 10:
		tags["many_chevrons"] = true

	# A chain is a cell that is smaller than one neighbour and larger than another.
	var is_smaller_end: Dictionary = {}
	var is_larger_end: Dictionary = {}
	for edge in edges:
		is_smaller_end[edge[0]] = true
		is_larger_end[edge[1]] = true
	for cell in range(N * N):
		if is_smaller_end.has(cell) and is_larger_end.has(cell):
			tags["chain"] = true

	for edge in edges:
		if int(givens.get(edge[1], -1)) == 2 or int(givens.get(edge[0], -1)) == 3:
			tags["forced_end"] = true

	var pairs: Dictionary = {}
	for pair in raw:
		pairs["%d:%d" % [pair[0], pair[1]]] = true
	for m in INTERIOR:
		var sides: Array = ["%d:%d" % [m - 1, m], "%d:%d" % [m, m + 1],
			"%d:%d" % [m - N, m], "%d:%d" % [m, m + N]]
		var boxed := true
		for side in sides:
			if not pairs.has(side):
				boxed = false
		if boxed:
			tags["boxed_cell"] = true

	var out: Array = tags.keys()
	out.sort()
	return out
