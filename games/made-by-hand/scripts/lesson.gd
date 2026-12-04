extends RefCounted
## Made by Hand: pure helpers for the First Slop lesson. The first time a Slop tile
## arrives on this device, the status line names its row and column and the tells to
## look for. Static functions only, no Node access.

const Rules = preload("res://scripts/rules.gd")


## The cell where a Slop tile arrived in this move, or -1. The spawn is the only tile
## that can be new: it sits in a cell empty after the slide and holds a Slop in `after`.
static func spawned_slop_cell(before: Array, dir: String, after: Array) -> int:
	var slid: Array = Rules.slide_board(before, dir)["board"]
	for i in range(mini(slid.size(), after.size())):
		if slid[i] == null and after[i] != null and after[i]["kind"] == "slop":
			return i
	return -1


## The one-time status sentence for a Slop that arrived in `cell` (0-based index).
static func message(cell: int) -> String:
	var row: int = cell / Rules.SIZE + 1
	var column: int = cell % Rules.SIZE + 1
	return "A Slop just arrived at row %d, column %d. Look for its tilted glyph and the extra stroke beside it. Merging it into a real tile makes Bait." % [row, column]
