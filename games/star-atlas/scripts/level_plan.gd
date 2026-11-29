extends RefCounted
## Idea tags for Star Atlas boards (the level plan, checked by tests/test_level_plan.gd).
## An idea is a size or a shape a region has, read from the board data alone. Mirrors
## ideas() in tools/levelgen/star-atlas.py: keep the two definitions in step.

const IDEA_NAMES := {
	"size5": "the 5x5 board, the core rule alone",  # z4: not ui
	"size6": "the 6x6 board",  # z4: not ui
	"size7": "the 7x7 board",  # z4: not ui
	"size8": "the 8x8 board",  # z4: not ui
	"tiny": "a region of two squares",  # z4: not ui
	"bar": "a straight region of three or more squares in one row or column",  # z4: not ui
	"l_shape": "an L-shaped region of three squares",  # z4: not ui
	"block": "a 2x2 square region",  # z4: not ui
	"t_shape": "a T-shaped region of four squares",  # z4: not ui
	"edge": "a region lying only along the outer border",  # z4: not ui
	"inland": "a region that does not touch the border",  # z4: not ui
	"large": "a region of at least twice the board's side in squares",  # z4: not ui
}


## Idea tags used by a board, as an Array of Strings (no duplicates).
static func ideas_in(level: Dictionary) -> Array:
	var n: int = int(level["size"])
	var regions: Array = level["regions"]
	var last: int = n - 1
	var out: Dictionary = {"size%d" % n: true}
	for rid in range(n):
		var cells: Array = []
		for i in range(n * n):
			if int(regions[i]) == rid:
				cells.append(i)
		var size: int = cells.size()
		var rows: Dictionary = {}
		var cols: Dictionary = {}
		var ring_all := true
		var ring_any := false
		var t_like := false
		for i in cells:
			var r: int = int(i / n)
			var c: int = i % n
			rows[r] = true
			cols[c] = true
			var on_ring: bool = r == 0 or r == last or c == 0 or c == last
			ring_all = ring_all and on_ring
			ring_any = ring_any or on_ring
			if size == 4 and _degree(regions, n, int(i)) == 3:
				t_like = true
		if size == 2:
			out["tiny"] = true
		if size >= 3 and (rows.size() == 1 or cols.size() == 1):
			out["bar"] = true
		if size == 3 and rows.size() == 2 and cols.size() == 2:
			out["l_shape"] = true
		if size == 4 and rows.size() == 2 and cols.size() == 2:
			out["block"] = true
		if t_like:
			out["t_shape"] = true
		if ring_all:
			out["edge"] = true
		if not ring_any:
			out["inland"] = true
		if size >= 2 * n:
			out["large"] = true
	return out.keys()


## Orthogonal neighbours of cell `i` that share its region.
static func _degree(regions: Array, n: int, i: int) -> int:
	var r: int = int(i / n)
	var c: int = i % n
	var rid: int = int(regions[i])
	var total := 0
	for step in [[r - 1, c], [r + 1, c], [r, c - 1], [r, c + 1]]:
		var rr: int = int(step[0])
		var cc: int = int(step[1])
		if rr >= 0 and rr < n and cc >= 0 and cc < n and int(regions[rr * n + cc]) == rid:
			total += 1
	return total
