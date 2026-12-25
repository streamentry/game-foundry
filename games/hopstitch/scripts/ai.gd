extends RefCounted
## The other sides, and the hint. They see the same star you do and nothing else: no dice, no
## look at what you have tapped. Lower cost is better: how far each button still has to go,
## with buttons left behind costing most.

const R = preload("res://scripts/rules.gd")

const LEVELS := ["gentle", "steady", "sharp"]
const TAIL := 0.045  # how much more a far button counts
const SIDEWAYS := 0.06  # a small pull towards the middle lane
const WALK := 0.6  # pull towards the nearest open hole of the far point
const NEXT := 0.9  # what the sharp level's own next move is worth now
const LOOK_AT := 12  # moves the sharp level thinks through
const OPENING_ROUNDS := 8
const NEXT_AT := 10  # follow-ups it weighs for each
const GENTLE_PICKS := 4
const GENTLE_HOPS := 2
const BACKTRACK := 2.5  # undoing one of its own last moves

static var _cost: Array = []  # goal -> cost of each hole
static var _far: Array = []  # hole -> distance to every hole


static func _make() -> void:
	for a in R.count():
		var row := PackedInt32Array()
		for b in R.count():
			row.append(R.distance(a, b))
		_far.append(row)
	for goal in 6:
		var tip: int = R.point(goal)[0]
		var lane := R.pos(tip).normalized()
		var costs := PackedFloat32Array()
		for h in R.count():
			var d: float = _far[h][tip]
			costs.append(d + d * d * TAIL + absf(R.pos(h).cross(lane)) * SIDEWAYS)
		_cost.append(costs)


## How far a side still has to go.
static func cost(board: PackedInt32Array, side: int, goal: int) -> float:
	if _cost.is_empty():
		_make()
	var costs: PackedFloat32Array = _cost[goal]
	var total := 0.0
	var late: Array[int] = []
	for h in board.size():
		if board[h] == side:
			total += costs[h]
			if R.point_of(h) != goal:
				late.append(h)
	# The way to the nearest hole still open, so the last buttons walk round a full front row.
	if not late.is_empty():
		var open: Array[int] = []
		for h in R.point(goal):
			if board[h] != side:
				open.append(h)
		for h in late:
			var row: PackedInt32Array = _far[h]
			var near := 99
			for o in open:
				near = mini(near, row[o])
			total += near * WALK
	return total


## {"from", "to", "path", "gain", "next"}: the move a level plays. {} when there is none.
static func choose(st: Dictionary, level: String, rng: RandomNumberGenerator) -> Dictionary:
	var side: int = st["turn"]
	var goal := R.goal_of(st, side)
	var now := cost(st["board"], side, goal)
	var left := _left_lately(st, side)
	var ranked: Array = []
	for m in R.all_moves(st):
		var gain := now - cost(R.moved(st["board"], m[0], m[1]), side, goal)
		if left.has(m[1]):
			gain -= BACKTRACK
		ranked.append({"from": m[0], "to": m[1], "path": m[2], "gain": gain, "next": 0.0, "value": gain + rng.randf() * 0.05})
	if ranked.is_empty():
		return {}
	_sort(ranked)
	if level == "gentle":
		var short := ranked.filter(func(m: Dictionary) -> bool: return m["path"].size() <= GENTLE_HOPS + 1)
		if not short.is_empty():
			ranked = short
		var good := ranked.slice(0, GENTLE_PICKS).filter(func(m: Dictionary) -> bool: return m["gain"] > 0.0)
		return ranked[0] if good.is_empty() else good[rng.randi() % good.size()]
	if level == "steady":
		return ranked[0]
	var best := ranked.slice(0, LOOK_AT)
	for m in best:
		m["next"] = _next_gain(st, m, side, goal)
		m["value"] += m["next"] * NEXT
	_sort(best)
	return best[0]


## A short game: every side's first moves are already made, all by the steady level, so
## nobody starts far ahead. The same number always gives the same star.
static func opening(n: int, first: int, number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["opening", number])
	var st := R.new_game(n, first)
	for _i in OPENING_ROUNDS * n:
		var m := choose(st, "steady", rng)
		st = R.play(st, m["from"], m["to"])
	return st


static func _sort(moves: Array) -> void:
	moves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["value"] > b["value"])


## The holes this side's buttons left in its last six moves.
static func _left_lately(st: Dictionary, side: int) -> Dictionary:
	var out := {}
	var seen := 0
	var i: int = st["log"].size() - 1
	while i >= 0 and seen < 6:
		if st["by"][i] == side:
			out[st["log"][i][0]] = true
			seen += 1
		i -= 1
	return out


## The best this side could do with its next move if nobody else moved.
static func _next_gain(st: Dictionary, m: Dictionary, side: int, goal: int) -> float:
	var then := {"n": st["n"], "turn": side, "winner": -1, "log": st["log"], "board": R.moved(st["board"], m["from"], m["to"])}
	if R.home_count(then, side) == 10:
		return 100.0  # this wins at once
	var now := cost(then["board"], side, goal)
	var moves: Array = R.all_moves(then)
	if moves.size() > NEXT_AT:  # weigh only the ones that bring a button furthest on
		var costs: PackedFloat32Array = _cost[goal]
		moves.sort_custom(func(a: Array, b: Array) -> bool: return costs[a[0]] - costs[a[1]] > costs[b[0]] - costs[b[1]])
		moves = moves.slice(0, NEXT_AT)
	var best := 0.0
	for x in moves:
		best = maxf(best, now - cost(R.moved(then["board"], x[0], x[1]), side, goal))
	return best


## A move for the player with the true reason for it. "kind" is one of: win, trade, home, tail, hop,
## setup, step, room.
static func hint(st: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var m := choose(st, "sharp", rng)
	if m.is_empty():
		return {}
	var side: int = st["turn"]
	var goal := R.goal_of(st, side)
	var now := cost(st["board"], side, goal)
	var open := 0.0  # the most any move gains at once
	for x in R.all_moves(st):
		open = maxf(open, now - cost(R.moved(st["board"], x[0], x[1]), side, goal))
	_explain(st, m, open)
	if m["kind"] == "step":
		# The sharp level looks two moves ahead and may pass over a better hop. No short reason would be
		# true for that, so the player is shown the move that gains most now.
		m = choose(st, "steady", rng)
		_explain(st, m, open)
	return m


## Adds what the reason needs: "kind", "hops" and the rows "closer" to the point across.
static func _explain(st: Dictionary, m: Dictionary, open: float) -> void:
	var side: int = st["turn"]
	var goal := R.goal_of(st, side)
	var hops: int = m["path"].size() - 1 if R.distance(m["from"], m["path"][1]) == 2 else 0
	m["hops"] = hops
	m["closer"] = R.rows_left(goal, m["from"]) - R.rows_left(goal, m["to"])
	var after := {"n": st["n"], "board": R.moved(st["board"], m["from"], m["to"])}
	var last := true
	for h in R.holes_of(st, side):
		last = last and R.rows_left(goal, h) <= R.rows_left(goal, m["from"])
	if R.home_count(after, side) == 10:
		m["kind"] = "win"
	elif R.is_trade(st, m["to"]):
		m["kind"] = "trade"
	elif R.point_of(m["to"]) == goal and R.point_of(m["from"]) != goal:
		m["kind"] = "home"
	elif R.point_of(m["from"]) == goal and m["closer"] > 0:
		m["kind"] = "room"
	elif last and m["closer"] > 0:
		m["kind"] = "tail"
	elif hops > 0 and m["closer"] > 0:
		m["kind"] = "hop"
	elif hops <= 1 and m["next"] > open + 0.01:
		m["kind"] = "setup"
	else:
		m["kind"] = "step"
