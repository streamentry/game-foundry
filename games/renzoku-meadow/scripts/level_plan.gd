extends RefCounted
## Ideas a board uses, computed from the board data (DESIGN.md § Level plan).
## tools/levelgen/renzoku-meadow.py tags_of() mirrors these rules; keep them in step.
## The core (Latin rule, a dot means the digits differ by one, one given) is not an idea.

const IDEA_NAMES := {
    "two_givens": "two given digits", # z4: not ui
    "corner_given": "a given digit in a corner square", # z4: not ui
    "centre_given": "a given digit in a central square", # z4: not ui
    "negative": "the no-dot rule is needed: the dots alone leave two answers", # z4: not ui
    "three_chains": "three straight runs of two dots", # z4: not ui
    "two_junctions": "two squares each touched by three dots", # z4: not ui
    "sparse": "eight or fewer dots", # z4: not ui
    "border_dense": "eight or more dots along the outer edge", # z4: not ui
    "centre_dots3": "three or more dots joining central squares", # z4: not ui
    "dense": "fourteen or more dots", # z4: not ui
    "very_sparse": "six or fewer dots", # z4: not ui
    "very_dense": "eighteen or more dots", # z4: not ui
}

const CORNERS := [0, 3, 12, 15]
const CENTRE := [5, 6, 9, 10]


## Sorted idea tags used by one board. Each tag is a key of IDEA_NAMES.
static func ideas_in(level: Dictionary) -> Array:
	var tags: Dictionary = {}
	var dots: Array = level["dots"]
	var givens: Array = level["givens"]
	var degree: Dictionary = {}
	var neighbours: Dictionary = {}
	var border_dots: int = 0
	var centre_dots: int = 0
	for dot in dots:
		var a: int = int(dot[0])
		var b: int = int(dot[1])
		degree[a] = int(degree.get(a, 0)) + 1
		degree[b] = int(degree.get(b, 0)) + 1
		_link(neighbours, a, b)
		_link(neighbours, b, a)
		if _is_border(a, b):
			border_dots += 1
		if CENTRE.has(a) and CENTRE.has(b):
			centre_dots += 1
	var chains: int = 0
	var junctions: int = 0
	for cell in degree:
		if int(degree[cell]) >= 3:
			junctions += 1
		var nb: Array = neighbours.get(cell, [])
		for i in range(nb.size()):
			for j in range(i + 1, nb.size()):
				var lo: int = mini(int(nb[i]), int(nb[j]))
				var hi: int = maxi(int(nb[i]), int(nb[j]))
				if lo + hi == 2 * int(cell):
					chains += 1
	for pair in givens:
		var cell: int = int(pair[0])
		if CORNERS.has(cell):
			tags["corner_given"] = true
		if CENTRE.has(cell):
			tags["centre_given"] = true
	var n: int = dots.size()
	if givens.size() == 2:
		tags["two_givens"] = true
	if junctions >= 2:
		tags["two_junctions"] = true
	if chains >= 3:
		tags["three_chains"] = true
	if border_dots >= 8:
		tags["border_dense"] = true
	if centre_dots >= 3:
		tags["centre_dots3"] = true
	if n >= 14:
		tags["dense"] = true
	if n >= 18:
		tags["very_dense"] = true
	if n <= 8:
		tags["sparse"] = true
	if n <= 6:
		tags["very_sparse"] = true
	if _positive_count(level) >= 2:
		tags["negative"] = true
	var out: Array = tags.keys()
	out.sort()
	return out


static func _link(map: Dictionary, a: int, b: int) -> void:
	if not map.has(a):
		map[a] = []
	map[a].append(b)


## True when both squares of a dot lie on the same outer edge of the 4x4 board.
@warning_ignore("integer_division")
static func _is_border(a: int, b: int) -> bool:
	var ra: int = a / 4
	var ca: int = a % 4
	var rb: int = b / 4
	var cb: int = b % 4
	return (ra == rb and (ra == 0 or ra == 3)) or (ca == cb and (ca == 0 or ca == 3))


## Number of solutions (capped at 2) under the dot rule alone: Latin rule, givens and
## marked edges differ by one. Unmarked edges are not checked. Two or more means the
## no-dot rule is needed for a unique answer. Mirrors renzoku-meadow.py positive_count().
static func _positive_count(level: Dictionary) -> int:
	var dotset: Dictionary = {}
	for dot in level["dots"]:
		dotset[_key(int(dot[0]), int(dot[1]))] = true
	var grid: Array = []
	grid.resize(16)
	grid.fill(0)
	for pair in level["givens"]:
		grid[int(pair[0])] = int(pair[1])
	for pair in level["givens"]:
		if not _legal(grid, dotset, int(pair[0]), int(pair[1])):
			return 0
	var count: Array = [0]
	_search(grid, dotset, 0, count)
	return count[0]


static func _search(grid: Array, dotset: Dictionary, i: int, count: Array) -> void:
	if count[0] >= 2:
		return
	if i == 16:
		count[0] += 1
		return
	if int(grid[i]) != 0:
		_search(grid, dotset, i + 1, count)
		return
	for v in range(1, 5):
		if _legal(grid, dotset, i, v):
			grid[i] = v
			_search(grid, dotset, i + 1, count)
			grid[i] = 0
			if count[0] >= 2:
				return


static func _legal(grid: Array, dotset: Dictionary, i: int, v: int) -> bool:
	var r: int = i / 4
	var c: int = i % 4
	for k in range(4):
		if k != c and int(grid[r * 4 + k]) == v:
			return false
		if k != r and int(grid[k * 4 + c]) == v:
			return false
	var neighbours: Array = []
	if c < 3:
		neighbours.append(i + 1)
	if c > 0:
		neighbours.append(i - 1)
	if r < 3:
		neighbours.append(i + 4)
	if r > 0:
		neighbours.append(i - 4)
	for other in neighbours:
		var lo: int = mini(i, other)
		var hi: int = maxi(i, other)
		if dotset.has(_key(lo, hi)) and int(grid[other]) != 0 and absi(int(grid[other]) - v) != 1:
			return false
	return true


static func _key(a: int, b: int) -> String:
	return "%d-%d" % [a, b]
