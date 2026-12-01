extends RefCounted
## Idea tags for a board: the layout and start features it uses, computed from the board data
## (size, types, initial, solution) and never from the board's index. tools/levelgen/pipe-garden.py
## static_tags() and dynamic_tags() mirror these definitions, and tests/test_level_plan.gd walks
## the whole board list with them. Ends (E), straights (I) and corners (L) are the tile kinds.

const IDEA_ORDER := ["size4", "size5", "ends_across", "dense_corners", "both_ends_inside",
		"corners_all_wrong", "straights_all_wrong", "one_tile_right", "ends_same_edge"]

const IDEA_NAMES := {
	"size4": "4 by 4 boards",  # z4: not ui
	"size5": "5 by 5 boards",  # z4: not ui
	"ends_across": "the two ends sit at least a board side apart",  # z4: not ui
	"dense_corners": "corner pieces make up two thirds of the board",  # z4: not ui
	"both_ends_inside": "both ends sit away from the edge",  # z4: not ui
	"one_tile_right": "exactly one piece starts in its answer orientation",  # z4: not ui
	"corners_all_wrong": "every corner piece starts in the wrong orientation",  # z4: not ui
	"straights_all_wrong": "every straight piece starts in the wrong orientation",  # z4: not ui
	"ends_same_edge": "both ends sit on the same edge of the board",  # z4: not ui
}


## Returns the idea tags of one board, in IDEA_ORDER. The level needs "size", "types",
## "initial" and "solution" (the reference orientations).
static func ideas_in(level: Dictionary) -> Array:
	var n: int = int(level.get("size", 3))
	var types: Array = level["types"]
	var initial: Array = level["initial"]
	var solution: Array = level["solution"]
	var found := {}
	if n == 4:
		found["size4"] = true
	if n == 5:
		found["size5"] = true

	var ends: Array = []
	var corners: int = 0
	var straights: int = 0
	for p in range(types.size()):
		var kind: String = str(types[p])
		if kind == "E":
			ends.append(p)
		elif kind == "L":
			corners += 1
		elif kind == "I":
			straights += 1
	var a: int = int(ends[0])
	var b: int = int(ends[1])
	if _inside(a, n) and _inside(b, n):
		found["both_ends_inside"] = true
	if absi(a / n - b / n) + absi(a % n - b % n) >= n:
		found["ends_across"] = true
	if 3 * corners >= 2 * n * n:
		found["dense_corners"] = true
	if (a / n == b / n and (a / n == 0 or a / n == n - 1)) or \
			(a % n == b % n and (a % n == 0 or a % n == n - 1)):
		found["ends_same_edge"] = true

	var correct: int = 0
	var corner_wrong: bool = true
	var straight_wrong: bool = true
	for p in range(types.size()):
		var is_right: bool = int(initial[p]) == int(solution[p])
		if is_right:
			correct += 1
		if str(types[p]) == "L" and is_right:
			corner_wrong = false
		if str(types[p]) == "I" and is_right:
			straight_wrong = false
	if correct == 1:
		found["one_tile_right"] = true
	if corner_wrong:
		found["corners_all_wrong"] = true
	if straight_wrong:
		found["straights_all_wrong"] = true

	var result: Array = []
	for tag in IDEA_ORDER:
		if found.has(tag):
			result.append(tag)
	return result


static func _inside(p: int, n: int) -> bool:
	var r: int = p / n
	var c: int = p % n
	return r > 0 and r < n - 1 and c > 0 and c < n - 1
