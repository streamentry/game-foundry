extends RefCounted
## Computer neighbours (DESIGN.md §Opponents). Static and pure: no nodes.
## Ines plays depth 1 with a seeded pick among near-best moves; Tomas searches to
## depth 5 and Odile to depth 9. Deepening stops at NODE_BUDGET nodes or
## TIME_BUDGET_US, and the last completed depth's move is returned. Tests pass
## timed = false, so the node cap alone decides and seeded games replay exactly.
const R = preload("res://scripts/rules.gd")

const NAMES := ["Ines", "Tomas", "Odile"]
const DEPTHS := [1, 5, 9]
const NODE_BUDGET := 40000
const TIME_BUDGET_US := 250000
const CHECK_EVERY := 256
## One stone of store difference, in evaluation units.
const STONE := 8
const WIN_VALUE := 100000
const INF_VALUE := 1 << 40


## Searched replies for levels 1 and 2, keyed by position. Level 0 is excluded
## because its pick depends on the rng.
static var _memo: Dictionary = {}
const MEMO_LIMIT := 4096


## Returns {pit, depth, nodes, value}. pit is -1 when the side has no legal move.
## `rng` is used only by Ines (level 0); pass a seeded generator for replays.
static func choose(board: Array, side: int, level: int, rng: RandomNumberGenerator = null, timed: bool = true) -> Dictionary:
	var moves: Array = R.legal(board, side)
	var out := {"pit": -1, "depth": 0, "nodes": 0, "value": 0}
	if moves.is_empty():
		return out
	var lv := clampi(level, 0, 2)
	if lv == 0:
		return _choose(board, side, lv, rng, timed, moves, out)
	var key := "%d|%d|%d|%s" % [side, lv, int(timed), str(board)]
	if _memo.has(key):
		return (_memo[key] as Dictionary).duplicate()
	var res := _choose(board, side, lv, rng, timed, moves, out)
	if _memo.size() >= MEMO_LIMIT:
		_memo.clear()
	_memo[key] = res.duplicate()
	return res


static func _choose(board: Array, side: int, lv: int, rng: RandomNumberGenerator, timed: bool, moves: Array, out: Dictionary) -> Dictionary:
	var ctx := {"nodes": 0, "abort": false, "timed": timed, "start": Time.get_ticks_usec()}
	var best := {"pit": moves[0], "value": -INF_VALUE, "values": {}}
	for depth in range(1, int(DEPTHS[lv]) + 1):
		var res := _root(board, side, depth, ctx)
		if bool(ctx["abort"]):
			break
		best = res
		out["depth"] = depth
	out["nodes"] = int(ctx["nodes"])
	out["value"] = int(best["value"])
	out["pit"] = int(best["pit"])
	if lv == 0 and rng != null:
		out["pit"] = _gentle_pick(moves, best["values"], int(best["value"]), rng, int(best["pit"]))
	return out


## Ines: a seeded pick among moves within one stone of the best value.
static func _gentle_pick(moves: Array, values: Dictionary, best_value: int, rng: RandomNumberGenerator, fallback: int) -> int:
	var close: Array = []
	for pit in moves:
		if values.has(pit) and int(values[pit]) >= best_value - STONE:
			close.append(pit)
	if close.is_empty():
		return fallback
	return int(close[rng.randi_range(0, close.size() - 1)])


static func _root(board: Array, side: int, depth: int, ctx: Dictionary) -> Dictionary:
	var best_pit := -1
	var best_value := -INF_VALUE
	var values := {}
	var alpha := -INF_VALUE
	for pit in R.legal(board, side):
		var r: Dictionary = R.sow(board, side, pit)
		var next: int = side if bool(r["extra_turn"]) else 1 - side
		var v := _search(r["board"], next, side, depth - 1, alpha, INF_VALUE, ctx)
		if bool(ctx["abort"]):
			break
		values[pit] = v
		if v > best_value:
			best_value = v
			best_pit = pit
		alpha = maxi(alpha, v)
	return {"pit": best_pit, "value": best_value, "values": values}


## Alpha-beta over the mover's side. An extra turn keeps the same side to move,
## so the maximising flag follows the side to move, not the ply.
static func _search(board: Array, side: int, root: int, depth: int, alpha: int, beta: int, ctx: Dictionary) -> int:
	ctx["nodes"] = int(ctx["nodes"]) + 1
	if _out_of_budget(ctx):
		ctx["abort"] = true
		return 0
	if R.game_over(board):
		return _terminal(board, root)
	if depth <= 0:
		return _eval(board, root)
	var maximizing := side == root
	var best: int = -INF_VALUE if maximizing else INF_VALUE
	var a := alpha
	var b := beta
	for pit in R.legal(board, side):
		var r: Dictionary = R.sow(board, side, pit)
		var next: int = side if bool(r["extra_turn"]) else 1 - side
		var v := _search(r["board"], next, root, depth - 1, a, b, ctx)
		if bool(ctx["abort"]):
			return 0
		if maximizing:
			best = maxi(best, v)
			a = maxi(a, v)
		else:
			best = mini(best, v)
			b = mini(b, v)
		if b <= a:
			break
	return best


static func _out_of_budget(ctx: Dictionary) -> bool:
	var nodes := int(ctx["nodes"])
	if nodes > NODE_BUDGET:
		return true
	if bool(ctx["timed"]) and nodes % CHECK_EVERY == 0:
		return Time.get_ticks_usec() - int(ctx["start"]) > TIME_BUDGET_US
	return false


## Store difference from `root`'s view, as stones.
static func _diff(board: Array, root: int) -> int:
	return R.score_of(board, root) - R.score_of(board, 1 - root)


## Evaluation: store difference, plus a small term for stones on each side.
static func _eval(board: Array, root: int) -> int:
	var own := R.side_stones(board, root)
	var theirs := R.side_stones(board, 1 - root)
	return _diff(board, root) * STONE + (own - theirs)


## Finished boards are swept first, so a win outranks any store lead.
static func _terminal(board: Array, root: int) -> int:
	var f: Array = R.finish(board)
	var diff := _diff(f, root)
	var bonus := 0
	if diff > 0:
		bonus = WIN_VALUE
	elif diff < 0:
		bonus = -WIN_VALUE
	return diff * STONE + bonus
