extends RefCounted
## Hint search for Pyramid Table: a winning move line from a position, found by a depth-first
## search that stops at a node budget or a wall-clock cap, whichever comes first. Pure: no
## scene access. Rules are in rules.gd.

const R = preload("res://scripts/rules.gd")


## A winning move list from `st`, or [] when none is found within the caps.
static func line(st: Dictionary, budget: int, time_ms: int) -> Array:
	var ctx := {"seen": {}, "steps": 0, "budget": budget, "deadline": Time.get_ticks_msec() + time_ms}
	var path: Array = []
	if _dfs(st, path, ctx):
		return path
	return []


static func _dfs(st: Dictionary, path: Array, ctx: Dictionary) -> bool:
	if R.won(st):
		return true
	if ctx["steps"] >= ctx["budget"] or Time.get_ticks_msec() >= ctx["deadline"]:
		return false
	var k := R.key(st)
	if ctx["seen"].has(k):
		return false
	ctx["seen"][k] = true
	ctx["steps"] += 1
	var scored: Array = []
	for m in R.legal_moves(st):
		scored.append([R.score(st, m), m])
	scored.sort_custom(func(x, y): return x[0] > y[0])
	for pair in scored:
		path.append(pair[1])
		if _dfs(R.apply(st, pair[1]), path, ctx):
			return true
		path.pop_back()
	return false
