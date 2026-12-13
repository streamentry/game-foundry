extends RefCounted
## One plain sentence saying why a hinted move is good (DESIGN §Core loop). Pure and static:
## reads the board and the move, never mutates either. Branches are checked in priority order.

const R = preload("res://scripts/rules.gd")
const WORDS: Array = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]


## Returns exactly one short sentence. Never empty. `searcher` names whoever chose the move
## in the last branch ("Rosa" for the neighbour hint, "the search" in two-player mode).
static func reason(board: Array, move: Dictionary, side: int, _jumps_required: bool, searcher: String = "Rosa") -> String:
	var caps: Array = move["captures"]
	if caps.size() >= 2:
		return "It takes %s." % WORDS[mini(caps.size(), 12)]
	if caps.size() == 1:
		return "It takes one."
	if move["crowns"]:
		return "It crowns a king."
	var path: Array = move["path"]
	var from: int = path[0]
	var end: int = path[path.size() - 1]
	var after: Array = R.apply(board, move)
	var threatened: Array = _victims(board, -side)
	if threatened.has(from) and not _victims(after, -side).has(end):
		return "It moves out of danger."
	var after_victims: Array = _victims(after, -side)
	if after_victims.is_empty():
		return "Nothing can jump it there."
	if not after_victims.has(end):
		return "It lands where it cannot be jumped."
	return "It is the strongest move %s sees." % searcher


## Indices of `by`'s opponent pieces that some capture by `by` could jump, on `board`.
static func _victims(board: Array, by: int) -> Array:
	var out: Array = []
	for m in R.captures(board, by):
		for j in m["captures"]:
			if not out.has(j):
				out.append(j)
	return out

