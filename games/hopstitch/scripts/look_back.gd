extends RefCounted
## Look back: your own turns in a finished game. Each turn shows your move and, when another
## legal hop would have come at least LEAST rows closer to the point across, that hop too.
## Pure and static: no nodes, no randomness. The same finished game always gives the same turns.

const R = preload("res://scripts/rules.gd")

const LEAST := 3  # rows closer a missed hop must be to count


## One entry per turn of yours from `lead` on, in game order:
## {"at", "path", "rows", "open", "open_rows"}. The board before each move is rebuilt from
## the moves before it, so the finished state is never changed.
static func turns(full: Dictionary, lead: int) -> Array:
	var out: Array = []
	var goal := R.goal_of(full, 0)
	var board: PackedInt32Array = R.new_game(full["n"], full["first"])["board"]
	var log: Array = full["log"]
	for i in log.size():
		if i >= lead and int(full["by"][i]) == 0:
			out.append(_turn(full, i, board, goal))
		board = R.moved(board, log[i][0], log[i][1])
	return out


## The turn at index `i` of the log, with the board as it was before that move.
static func _turn(full: Dictionary, i: int, board: PackedInt32Array, goal: int) -> Dictionary:
	var path: Array = full["paths"][i]
	var rows := R.rows_left(goal, path[0]) - R.rows_left(goal, path[-1])
	var state := {"n": full["n"], "turn": 0, "winner": -1, "log": full["log"].slice(0, i), "board": board}
	var open: Array = []
	var best := -1000
	for m in R.all_moves(state):  # first found wins a tie
		if _is_hop(m[2]):
			var closer: int = R.rows_left(goal, m[0]) - R.rows_left(goal, m[1])
			if closer > best:
				best = closer
				open = m[2]
	# No missed hop when it is not clearly better, or when this move ended the game.
	var ended: bool = i == full["log"].size() - 1 and int(full["winner"]) != -1
	if open.is_empty() or best - rows < LEAST or ended:
		return {"at": i, "path": path, "rows": rows, "open": [], "open_rows": 0}
	return {"at": i, "path": path, "rows": rows, "open": open, "open_rows": best}


## The turn with the largest open_rows - rows among those with a missed hop; the earliest on a
## tie. -1 when no turn has one.
static func widest(list: Array) -> int:
	var out := -1
	var best := -1000
	for k in list.size():
		var t: Dictionary = list[k]
		if not t["open"].is_empty() and int(t["open_rows"]) - int(t["rows"]) > best:
			best = int(t["open_rows"]) - int(t["rows"])
			out = k
	return out


## The most hops in one of your own moves from `lead` on. A step counts 0.
static func longest_hop(full: Dictionary, lead: int) -> int:
	var out := 0
	for i in full["log"].size():
		if i >= lead and int(full["by"][i]) == 0:
			out = maxi(out, _hops(full["paths"][i]))
	return out


static func _is_hop(path: Array) -> bool:
	return path.size() >= 2 and R.distance(path[0], path[1]) == 2


static func _hops(path: Array) -> int:
	return path.size() - 1 if _is_hop(path) else 0
