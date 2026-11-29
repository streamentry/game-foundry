extends RefCounted
## Ideas a board uses, computed from the board data (see DESIGN.md, Level plan): its size,
## its numbered endpoints and the reference solution (level["solution"]). Mirrors
## idea_tags() in tools/levelgen/numberlink-paths.py; the two must agree.

## Plain names of the ideas a board can add. Keys must match the tags in ideas_in().
const IDEA_NAMES := {
	"corner": "a route end on a corner square",  # z4: not ui
	"touch": "ends of two different routes side by side",  # z4: not ui
	"pairs3": "a third pair",  # z4: not ui
	"pairs4": "a fourth pair",  # z4: not ui
	"pairs5": "a fifth pair",  # z4: not ui
	"big5": "a 5x5 board",  # z4: not ui
	"big6": "a 6x6 board",  # z4: not ui
	"big7": "a 7x7 board",  # z4: not ui
	"centre": "a route end in the middle of a 5x5 or larger board",  # z4: not ui
	"hug": "a route that covers a whole outer side with both its ends on that side",  # z4: not ui
	"long": "a long route: at least three squares per side of the board",  # z4: not ui
	"sameside": "a pair with both ends on one outer side",  # z4: not ui
}


## Idea tags of one board, in no particular order.
static func ideas_in(level: Dictionary) -> Array:
	var n: int = int(level["size"])
	var solution: Array = level["solution"]
	var ends: Dictionary = {}
	var ends_of: Dictionary = {}
	for e in level["endpoints"]:
		var cell: int = int(e[0])
		var colour: int = int(e[1])
		ends[cell] = colour
		if not ends_of.has(colour):
			ends_of[colour] = []
		ends_of[colour].append(cell)
	var found: Dictionary = {}
	var corners: Array = [0, n - 1, n * (n - 1), n * n - 1]
	for cell in ends:
		if corners.has(cell):
			found["corner"] = true
		for q in _neighbours(cell, n):
			if ends.has(q) and ends[q] != ends[cell]:
				found["touch"] = true
	var k: int = ends_of.size()
	if k >= 3:
		found["pairs3"] = true
	if k >= 4:
		found["pairs4"] = true
	if k >= 5:
		found["pairs5"] = true
	if n >= 5:
		found["big5"] = true
	if n >= 6:
		found["big6"] = true
	if n >= 7:
		found["big7"] = true
	if n >= 5:
		for colour in ends_of:
			var a: int = ends_of[colour][0]
			var b: int = ends_of[colour][1]
			for side in _sides(n):
				if side.has(a) and side.has(b):
					found["sameside"] = true
		for cell in _middle(n):
			if ends.has(cell):
				found["centre"] = true
		for side in _sides(n):
			var colour: int = int(solution[side[0]])
			var uniform := true
			for p in side:
				if int(solution[p]) != colour:
					uniform = false
			if uniform and ends_of.has(colour) and side.has(ends_of[colour][0]) and side.has(ends_of[colour][1]):
				found["hug"] = true
		var counts: Dictionary = {}
		for p in solution:
			counts[int(p)] = int(counts.get(int(p), 0)) + 1
		for colour in counts:
			if int(counts[colour]) >= 3 * n:
				found["long"] = true
	return found.keys()


static func _neighbours(p: int, n: int) -> Array:
	var out: Array = []
	var r: int = p / n
	var c: int = p % n
	if r > 0:
		out.append(p - n)
	if r < n - 1:
		out.append(p + n)
	if c > 0:
		out.append(p - 1)
	if c < n - 1:
		out.append(p + 1)
	return out


## The four outer sides as cell lists: top, bottom, left, right.
static func _sides(n: int) -> Array:
	var top: Array = []
	var bottom: Array = []
	var left: Array = []
	var right: Array = []
	for i in range(n):
		top.append(i)
		bottom.append((n - 1) * n + i)
		left.append(i * n)
		right.append(i * n + n - 1)
	return [top, bottom, left, right]


## The middle cell of an odd board, or the middle 2x2 block of an even board.
static func _middle(n: int) -> Array:
	if n % 2 == 1:
		var mid: int = (n >> 1) * n + (n >> 1)
		return [mid]
	var h: int = n >> 1
	return [(h - 1) * n + h - 1, (h - 1) * n + h, h * n + h - 1, h * n + h]
