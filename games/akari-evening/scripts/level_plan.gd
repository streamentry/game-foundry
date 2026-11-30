extends RefCounted
## Ideas a board uses, computed from the board data (see DESIGN.md, Level plan).
## The data is the board itself: its size, numbered walls and reference lamps
## (level["lamps"], from Rules.lamps of the reference solution). Mirrors the
## tags_of() function in tools/levelgen/akari-evening.py.

const Rules = preload("res://scripts/rules.gd")
const CROWDED_WALLS := 10
const VERY_CROWDED_WALLS := 16
const MANY_LAMPS := 8

## Plain names of the ideas a board can add. Keys must match the tags in ideas_in().
const IDEA_NAMES := {
	"zero": "a numbered wall with 0: no lamp may touch it", # z4: not ui
	"corner": "a numbered wall in a corner square", # z4: not ui
	"big5": "a 5x5 board", # z4: not ui
	"touch": "two numbered walls side by side", # z4: not ui
	"three": "a numbered wall with 3 lamps around it", # z4: not ui
	"isolated": "an open square boxed in by walls or the edge: its lamp is forced", # z4: not ui
	"big6": "a 6x6 board", # z4: not ui
	"four": "a numbered wall with 4 lamps around it", # z4: not ui
	"corridor": "a full row or column with no walls, so one lamp lights all of it", # z4: not ui
	"crowded": "ten or more numbered walls", # z4: not ui
	"many": "eight or more lamps in the solution", # z4: not ui
	"centre": "a numbered wall in the middle of a 6x6 or 7x7 board", # z4: not ui
	"big7": "a 7x7 board", # z4: not ui
	"very_crowded": "sixteen or more numbered walls", # z4: not ui
}


## Idea tags of one board, in no particular order.
static func ideas_in(level: Dictionary) -> Array:
	var n: int = Rules.size_of(level)
	var walls: Dictionary = Rules.wall_map(level)
	var lamps: Array = level.get("lamps", [])
	var tags: Array = []
	var values: Dictionary = {}
	for p in walls:
		values[walls[p]] = true
	if values.has(0):
		tags.append("zero")
	if values.has(3):
		tags.append("three")
	if values.has(4):
		tags.append("four")
	for p in walls:
		if _is_corner(int(p), n):
			tags.append("corner")
			break
	for p in walls:
		if _has_wall_neighbour(int(p), n, walls):
			tags.append("touch")
			break
	for p in range(n * n):
		if not walls.has(p) and _all_neighbours_walls(p, n, walls):
			tags.append("isolated")
			break
	if _has_empty_line(n, walls):
		tags.append("corridor")
	if walls.size() >= CROWDED_WALLS:
		tags.append("crowded")
	if walls.size() >= VERY_CROWDED_WALLS:
		tags.append("very_crowded")
	if lamps.size() >= MANY_LAMPS:
		tags.append("many")
	if n >= 5:
		tags.append("big5")
	if n >= 6:
		tags.append("big6")
	if n >= 7:
		tags.append("big7")
	if n >= 6:
		for p in walls:
			if _is_centre(int(p), n):
				tags.append("centre")
				break
	return tags


static func _is_corner(p: int, n: int) -> bool:
	return p == 0 or p == n - 1 or p == n * (n - 1) or p == n * n - 1


## The middle 2x2 block of a board: rows and columns n/2 - 1 and n/2.
static func _is_centre(p: int, n: int) -> bool:
	var mid_a: int = (n >> 1) - 1
	var mid_b: int = n >> 1
	var r: int = floori(p / float(n))
	var c: int = p - r * n
	return (r == mid_a or r == mid_b) and (c == mid_a or c == mid_b)


static func _has_wall_neighbour(p: int, n: int, walls: Dictionary) -> bool:
	for q in Rules.neighbors(p, n):
		if walls.has(q):
			return true
	return false


static func _all_neighbours_walls(p: int, n: int, walls: Dictionary) -> bool:
	for q in Rules.neighbors(p, n):
		if not walls.has(q):
			return false
	return true


## True when some row or some column holds no numbered wall.
static func _has_empty_line(n: int, walls: Dictionary) -> bool:
	for k in range(n):
		var row_free := true
		var col_free := true
		for j in range(n):
			if walls.has(k * n + j):
				row_free = false
			if walls.has(j * n + k):
				col_free = false
		if row_free or col_free:
			return true
	return false
