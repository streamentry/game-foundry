extends RefCounted
## Look back: the one hedge that gave the most fields away while a safe hedge was still open.
## Pure and static: no nodes, no randomness. A board is rebuilt from its move list, one hedge
## at a time, so the same finished game always names the same hedge.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")


## {} or {"at": index in st["log"], "gave": fields}. Only hedges planted by side 0 count, or by
## either side when `two` is true. The largest gift wins; the earliest one wins a tie.
static func costly(st: Dictionary, two: bool) -> Dictionary:
	var n: int = st["n"]
	var moves: Array = st["log"]
	var by: Array = st["by"]
	var drawn := PackedByteArray()
	drawn.resize(R.edge_count(n))
	var best := {}
	for i in moves.size():
		var e: int = moves[i]
		if (two or int(by[i]) == 0) and R.closes(n, drawn, e).is_empty() \
				and AI.left_open(n, drawn).is_empty() and not AI.safe_left(n, drawn).is_empty():
			var gave := R.gives(n, drawn, e)
			if gave > 0 and (best.is_empty() or gave > int(best["gave"])):
				best = {"at": i, "gave": gave}
		drawn[e] = 1
	return best
