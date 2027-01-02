extends RefCounted
# Counts the solutions of a Region Digits puzzle, up to a limit. Pure logic.
# Search: always branch on the blank cell with the fewest legal digits; stop at the limit.

const Grid := preload("res://scripts/suguru/grid.gd")


class Search:
	extends RefCounted

	var w: int
	var h: int
	var regions: Array
	var sizes: Dictionary
	var values: Array
	var limit: int
	var found: int = 0
	var first: Array = []

	func _init(puzzle: Dictionary, max_count: int) -> void:
		w = puzzle["w"]
		h = puzzle["h"]
		regions = puzzle["regions"]
		sizes = Grid.region_sizes(regions)
		values = (puzzle["givens"] as Array).duplicate()
		limit = max_count

	func candidates(i: int) -> Array:
		var out: Array = []
		for v in range(1, int(sizes[regions[i]]) + 1):
			if not Grid.conflicts(w, h, regions, values, i, v):
				out.append(v)
		return out

	func walk() -> void:
		if found >= limit:
			return
		var best := -1
		var best_options: Array = []
		for i in range(values.size()):
			if int(values[i]) != 0:
				continue
			var options := candidates(i)
			if options.is_empty():
				return
			if best == -1 or options.size() < best_options.size():
				best = i
				best_options = options
		if best == -1:
			found += 1
			if first.is_empty():
				first = values.duplicate()
			return
		for v in best_options:
			values[best] = v
			walk()
			values[best] = 0
			if found >= limit:
				return


# Returns {"count": int, "solution": Array}. "solution" is the first answer found, or [] if none.
static func count_solutions(puzzle: Dictionary, limit: int = 2) -> Dictionary:
	var search := Search.new(puzzle, limit)
	for i in range(search.values.size()):
		var g := int(search.values[i])
		if g == 0:
			continue
		if g < 1 or g > int(search.sizes[search.regions[i]]):
			return {"count": 0, "solution": []}
		if Grid.conflicts(search.w, search.h, search.regions, search.values, i, g):
			return {"count": 0, "solution": []}
	search.walk()
	return {"count": search.found, "solution": search.first}
