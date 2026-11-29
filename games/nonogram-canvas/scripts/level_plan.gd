extends RefCounted
## Idea tags for Nonogram Canvas boards. An idea is something a board asks the player
## to handle: a clue shape, a board size, a density, a deeper line-logic pass. ideas_in()
## derives the tags from the board data (clues, plus the solution for the two picture
## ideas), so the schedule can be checked without a lookup table by index.
## The same rules live in tools/levelgen/nonogram-canvas.py (tags_of); keep them in step.

const Hints := preload("res://scripts/hints.gd")
const Rules := preload("res://scripts/rules.gd")

const FILLED := 1
const CROSS := 2

const IDEA_NAMES := {
	"overlap": "a clue alone fixes some filled squares (core line logic)",  # z4: not ui
	"zero_line": "an empty line (clue 0)",  # z4: not ui
	"three_block": "a line with three blocks",  # z4: not ui
	"edge_filled": "an end square is fixed by a clue that is not a full line",  # z4: not ui
	"dense": "a dense picture (60 % or more filled)",  # z4: not ui
	"size6": "a 6x6 board",  # z4: not ui
	"long_block": "a block of four or more squares",  # z4: not ui
	"sparse": "a sparse picture (30 % or less filled)",  # z4: not ui
	"wide_block": "a block of five or more squares",  # z4: not ui
	"paired_blocks": "a line with two blocks of two or more",  # z4: not ui
	"hollow": "the centre squares are empty",  # z4: not ui
	"several_rounds": "line logic needs three passes",  # z4: not ui
	"corner": "a corner square is filled (6x6 only)",  # z4: not ui
}


## Sorted idea tags of one board. The board may carry "solution" (flat mask, 1 = filled)
## for the corner and hollow ideas; without it those two are never reported.
static func ideas_in(level: Dictionary) -> Array:
	var n: int = Rules.side(level)
	var rows: Array = level["rows"]
	var cols: Array = level["cols"]
	var tags := {}
	if n == 6:
		tags["size6"] = true
	var filled := 0
	for clue in rows:
		for value in clue:
			filled += int(value)
	if 10 * filled >= 6 * n * n:
		tags["dense"] = true
	if 10 * filled <= 3 * n * n:
		tags["sparse"] = true
	var blank: Array = []
	blank.resize(n)
	blank.fill(0)
	for clue in rows + cols:
		if clue.is_empty():
			tags["zero_line"] = true
			continue
		var full: bool = clue.size() == 1 and int(clue[0]) == n
		if clue.size() == 2 and int(clue[0]) >= 2 and int(clue[1]) >= 2:
			tags["paired_blocks"] = true
		if clue.size() >= 3:
			tags["three_block"] = true
		var longest := 0
		for value in clue:
			longest = maxi(longest, int(value))
		if not full and longest >= 4:
			tags["long_block"] = true
		if not full and longest >= 5:
			tags["wide_block"] = true
		var forced: Array = Hints._forced(clue, blank)
		for value in forced:
			if int(value) == FILLED:
				tags["overlap"] = true
		if not full and (int(forced[0]) == FILLED or int(forced[n - 1]) == FILLED):
			tags["edge_filled"] = true
	var solution: Array = level.get("solution", [])
	if solution.size() == n * n:
		if n == 6 and (_filled_at(solution, n, 0, 0) or _filled_at(solution, n, 0, n - 1)
				or _filled_at(solution, n, n - 1, 0) or _filled_at(solution, n, n - 1, n - 1)):
			tags["corner"] = true
		var middle := [(n >> 1) - 1, n >> 1] if n % 2 == 0 else [n >> 1]
		var hollow := true
		for r in middle:
			for c in middle:
				if _filled_at(solution, n, r, c):
					hollow = false
		if hollow:
			tags["hollow"] = true
	var rounds: int = line_rounds(level)
	if rounds >= 3:
		tags["several_rounds"] = true
	var out: Array = tags.keys()
	out.sort()
	return out


## Passes of line-by-line deduction from a blank board, rows then columns, until every
## square is known. -1 when line logic stalls first. Mirrors the generator's line_rounds.
static func line_rounds(level: Dictionary) -> int:
	var n: int = Rules.side(level)
	var rows: Array = level["rows"]
	var cols: Array = level["cols"]
	var grid: Array = []
	for r in range(n):
		var blank_row: Array = []
		blank_row.resize(n)
		blank_row.fill(0)
		grid.append(blank_row)
	for rnd in range(1, 2 * n * n + 1):
		var changed := false
		for r in range(n):
			var forced: Array = Hints._forced(rows[r], grid[r].duplicate())
			for c in range(n):
				if int(forced[c]) != 0 and int(grid[r][c]) != int(forced[c]):
					grid[r][c] = int(forced[c])
					changed = true
		for c in range(n):
			var known: Array = []
			for r in range(n):
				known.append(int(grid[r][c]))
			var forced_col: Array = Hints._forced(cols[c], known)
			for r in range(n):
				if int(forced_col[r]) != 0 and int(grid[r][c]) != int(forced_col[r]):
					grid[r][c] = int(forced_col[r])
					changed = true
		var all_known := true
		for r in range(n):
			for c in range(n):
				if int(grid[r][c]) == 0:
					all_known = false
		if all_known:
			return rnd
		if not changed:
			return -1
	return -1


static func _filled_at(solution: Array, n: int, row: int, col: int) -> bool:
	return int(solution[row * n + col]) == FILLED
