extends RefCounted
## Idea tags for a board: the rules and layout features it uses, computed from the mask and
## the runs (never from the board's index). tools/levelgen/kakuro-compass.py idea_tags() mirrors
## these definitions, and tests/test_level_plan.gd walks the whole board list with them.
## The interior of a board is the (n - 2) by (n - 2) squares inside its black border.

const IDEA_ORDER := ["short", "forced_pair", "forced_long", "cross_force", "size6", "run4",
		"sparse", "big_sum", "dense", "size7", "run5", "crowded", "double_cross"]

const IDEA_NAMES := {
	"short": "two- and three-square runs (the core rule on the smallest board)", # z4: not ui
	"forced_pair": "a two-square run whose sum fixes both digits (3 is 1 and 2)", # z4: not ui
	"forced_long": "a run of three or more squares whose sum fixes its digits (6 is 1, 2 and 3)", # z4: not ui
	"cross_force": "a square whose across and down runs leave it only one digit", # z4: not ui
	"size6": "6 by 6 boards", # z4: not ui
	"run4": "four-square runs", # z4: not ui
	"big_sum": "a run sum of 30 or more", # z4: not ui
	"dense": "a dense grid (at least 60 percent of the inner squares open)", # z4: not ui
	"size7": "7 by 7 boards", # z4: not ui
	"run5": "five-square runs", # z4: not ui
	"crowded": "a grid with 11 or more clue runs", # z4: not ui
	"double_cross": "two squares whose across and down runs each leave one digit", # z4: not ui
	"sparse": "a sparse grid (at most half the inner squares open)", # z4: not ui
}


## Returns the idea tags of one board, in IDEA_ORDER.
static func ideas_in(level: Dictionary) -> Array:
	var n: int = int(level["size"])
	var mask: Array = level["mask"]
	var runs: Array = level["runs"]
	var open_n: int = 0
	for row in mask:
		open_n += str(row).count(".")
	var interior: int = (n - 2) * (n - 2)
	var found_tags := {}
	var longest: int = 0
	var unions: Array = []
	for run in runs:
		var length: int = (run["cells"] as Array).size()
		var target: int = int(run["target"])
		var found: Array = subset_masks(length, target)
		var union := 0
		for m in found:
			union |= int(m)
		unions.append(union)
		longest = maxi(longest, length)
		if length == 2 or length == 3:
			found_tags["short"] = true
		if found.size() == 1 and length == 2:
			found_tags["forced_pair"] = true
		if found.size() == 1 and length >= 3:
			found_tags["forced_long"] = true
		if target >= 30:
			found_tags["big_sum"] = true
	if longest >= 4:
		found_tags["run4"] = true
	if longest >= 5:
		found_tags["run5"] = true
	if n == 6:
		found_tags["size6"] = true
	if n == 7:
		found_tags["size7"] = true
	if n >= 6 and open_n * 5 >= 3 * interior:
		found_tags["dense"] = true
	if n >= 6 and open_n * 2 <= interior:
		found_tags["sparse"] = true
	if runs.size() >= 11:
		found_tags["crowded"] = true
	var forced_cells: int = _forced_cross_count(runs, unions)
	if forced_cells >= 1:
		found_tags["cross_force"] = true
	if forced_cells >= 2:
		found_tags["double_cross"] = true

	var result: Array = []
	for tag in IDEA_ORDER:
		if found_tags.has(tag):
			result.append(tag)
	return result


## Number of open squares whose across and down runs leave exactly one common digit.
static func _forced_cross_count(runs: Array, unions: Array) -> int:
	var across := {}
	var down := {}
	for k in range(runs.size()):
		var run: Dictionary = runs[k]
		for cell in run["cells"]:
			if str(run["direction"]) == "A":
				across[int(cell)] = k
			else:
				down[int(cell)] = k
	var count := 0
	for cell in across:
		if down.has(cell):
			var both: int = int(unions[across[cell]]) & int(unions[down[cell]])
			if _popcount(both) == 1:
				count += 1
	return count


## Bitmasks (bit d-1 set for digit d) of every set of `length` distinct digits 1-9 summing to total.
static func subset_masks(length: int, total: int) -> Array:
	var found: Array = []
	for m in range(1, 512):
		var count := 0
		var sum := 0
		for d in range(1, 10):
			if (m >> (d - 1)) & 1:
				count += 1
				sum += d
		if count == length and sum == total:
			found.append(m)
	return found


static func _popcount(value: int) -> int:
	var count := 0
	var v := value
	while v != 0:
		count += v & 1
		v >>= 1
	return count
