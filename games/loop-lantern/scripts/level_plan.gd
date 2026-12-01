extends RefCounted
## Ideas a board uses, computed from its size and visible clues (DESIGN.md § Level plan).
## A size tag is the board's side. A clue tag is a feature of the numbers and their
## squares. Density tags count the visible clues. The rules match tags_of() in
## tools/levelgen/loop-lantern.py, so the generator and the game agree. Pure: no UI, no
## randomness, nothing looked up by board number.

const IDEA_NAMES := {
	"zero": "a clue of 0 (no side of that square is in the loop)",  # z4: not ui
	"corner": "a clue in a corner square",  # z4: not ui
	"three": "a clue of 3",  # z4: not ui
	"three_zero": "a 3 and a 0 side by side",  # z4: not ui
	"sparse": "few clues (40% or fewer of the squares)",  # z4: not ui
	"three_pair": "two 3s side by side",  # z4: not ui
	"very_sparse": "very few clues (30% or fewer of the squares)",  # z4: not ui
	"corner2": "a 2 in a corner",  # z4: not ui
	"size4": "the 4 by 4 board",  # z4: not ui
	"zero_pair": "two 0s side by side",  # z4: not ui
	"corner3": "a 3 in a corner",  # z4: not ui
	"corner0": "a 0 in a corner",  # z4: not ui
	"size5": "the 5 by 5 board",  # z4: not ui
	"size6": "the 6 by 6 board",  # z4: not ui
	"size7": "the 7 by 7 board",  # z4: not ui
}

## The order the ideas are listed in. Keys are the same as IDEA_NAMES.
const IDEA_ORDER := [
	"zero", "corner", "three", "three_zero", "sparse", "three_pair", "very_sparse",  # z4: not ui
	"corner2", "size4", "zero_pair", "corner3", "corner0", "size5", "size6", "size7",  # z4: not ui
]

const SIDE_TAG := {4: "size4", 5: "size5", 6: "size6", 7: "size7"}
const SPARSE_PCT := 40
const VERY_SPARSE_PCT := 30


## Idea tags a board uses, in IDEA_ORDER. level needs "size" and a flat "clues" list
## (-1 for a blank square, otherwise the number), row-major.
static func ideas_in(level: Dictionary) -> Array:
	var n: int = int(level.get("size", 0))
	var clues: Array = level.get("clues", [])
	var tags: Dictionary = {}
	if SIDE_TAG.has(n):
		tags[SIDE_TAG[n]] = true
	var corners: Array = [0, n - 1, n * (n - 1), n * n - 1]
	var shown: int = 0
	for i in range(clues.size()):
		var v: int = int(clues[i])
		if v < 0:
			continue
		shown += 1
		if v == 0:
			tags["zero"] = true
		if v == 3:
			tags["three"] = true
		if corners.has(i):
			tags["corner"] = true
			if v == 0:
				tags["corner0"] = true
			if v == 2:
				tags["corner2"] = true
			if v == 3:
				tags["corner3"] = true
		var row: int = i / n
		var col: int = i % n
		if col < n - 1:
			_pair(tags, v, int(clues[i + 1]))
		if row < n - 1:
			_pair(tags, v, int(clues[i + n]))
	if shown * 100 <= SPARSE_PCT * n * n:
		tags["sparse"] = true
	if shown * 100 <= VERY_SPARSE_PCT * n * n:
		tags["very_sparse"] = true
	var out: Array = []
	for tag in IDEA_ORDER:
		if tags.has(tag):
			out.append(tag)
	return out


## Two side-by-side clues. A value of -1 is a blank square and makes no pair.
static func _pair(tags: Dictionary, v: int, w: int) -> void:
	if v < 0 or w < 0:
		return
	if (v == 0 and w == 3) or (v == 3 and w == 0):
		tags["three_zero"] = true
	elif v == 3 and w == 3:
		tags["three_pair"] = true
	elif v == 0 and w == 0:
		tags["zero_pair"] = true
