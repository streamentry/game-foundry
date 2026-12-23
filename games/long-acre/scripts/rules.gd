extends RefCounted
## Dots and Boxes rules. Pure and static: no nodes, no randomness.
##
## Edges are numbered with all horizontal hedges first (row by row), then all vertical ones.
## A state is derived from its move list, so undo and saves are a replay:
##   {n, first, log: Array[int], by: Array[int] (who planted each), drawn: PackedByteArray, boxes: Array (0 open, 1, 2 owner),
##    turn: 0 or 1, score: [int, int]}

const SIZES := [4, 5, 6, 7]

static var _box_edges := {}
static var _edge_boxes := {}


static func edge_count(n: int) -> int:
	return 2 * n * (n + 1)


static func _build(n: int) -> void:
	var sides: Array = []
	var touching: Array = []
	for _e in edge_count(n):
		touching.append([])
	var h := n * (n + 1)
	for r in n:
		for c in n:
			var es := [r * n + c, h + r * (n + 1) + c + 1, (r + 1) * n + c, h + r * (n + 1) + c]
			sides.append(es)
			for e in es:
				touching[e].append(r * n + c)
	_box_edges[n] = sides
	_edge_boxes[n] = touching


## Per field: its four edges, clockwise from the top.
static func box_edges(n: int) -> Array:
	if not _box_edges.has(n):
		_build(n)
	return _box_edges[n]


## Per edge: the one or two fields beside it.
static func edge_boxes(n: int) -> Array:
	if not _edge_boxes.has(n):
		_build(n)
	return _edge_boxes[n]


static func is_horizontal(n: int, e: int) -> bool:
	return e < n * (n + 1)


## The two posts an edge joins, as (column, row).
static func edge_posts(n: int, e: int) -> Array:
	var h := n * (n + 1)
	if e < h:
		var p := Vector2(e % n, floorf(float(e) / n))
		return [p, p + Vector2.RIGHT]
	var q := Vector2((e - h) % (n + 1), floorf(float(e - h) / (n + 1)))
	return [q, q + Vector2.DOWN]


static func new_game(n: int, first: int) -> Dictionary:
	var drawn := PackedByteArray()
	drawn.resize(edge_count(n))
	var boxes: Array = []
	boxes.resize(n * n)
	boxes.fill(0)
	return {"n": n, "first": first, "log": [], "by": [], "drawn": drawn, "boxes": boxes, "turn": first, "score": [0, 0]}


static func can_play(st: Dictionary, e: int) -> bool:
	return e >= 0 and e < st["drawn"].size() and st["drawn"][e] == 0


## Fields that planting `e` would close.
static func closes(n: int, drawn: PackedByteArray, e: int) -> Array:
	var out: Array = []
	for b in edge_boxes(n)[e]:
		var left := 0
		for s in box_edges(n)[b]:
			if drawn[s] == 0:
				left += 1
		if left == 1 and drawn[e] == 0:
			out.append(b)
	return out


## The state after the side to move plants `e`. An illegal move returns the same state.
static func play(st: Dictionary, e: int) -> Dictionary:
	if not can_play(st, e):
		return st
	var next := st.duplicate(true)
	var won := closes(st["n"], st["drawn"], e)
	next["drawn"][e] = 1
	next["log"].append(e)
	next["by"].append(int(st["turn"]))
	for b in won:
		next["boxes"][b] = int(st["turn"]) + 1
		next["score"][st["turn"]] += 1
	if won.is_empty():
		next["turn"] = 1 - int(st["turn"])
	return next


static func open_edges(st: Dictionary) -> Array:
	var out: Array = []
	for e in st["drawn"].size():
		if st["drawn"][e] == 0:
			out.append(e)
	return out


static func is_over(st: Dictionary) -> bool:
	return st["log"].size() == st["drawn"].size()


## 0 or 1, or -1 for a tie.
static func winner(st: Dictionary) -> int:
	return -1 if st["score"][0] == st["score"][1] else (0 if st["score"][0] > st["score"][1] else 1)


## Rebuilds a state from untrusted data; {} when anything is wrong.
static func replay(n: int, first: int, moves: Array) -> Dictionary:
	if not n in SIZES or not first in [0, 1] or moves.size() > edge_count(n):
		return {}
	var st := new_game(n, first)
	for m in moves:
		if not (m is int or m is float) or float(m) != floorf(float(m)) or not can_play(st, int(m)):
			return {}
		# Applied in place: this state is private until it is returned.
		var e := int(m)
		var won := closes(n, st["drawn"], e)
		st["drawn"][e] = 1
		st["log"].append(e)
		st["by"].append(int(st["turn"]))
		for b in won:
			st["boxes"][b] = int(st["turn"]) + 1
			st["score"][st["turn"]] += 1
		if won.is_empty():
			st["turn"] = 1 - int(st["turn"])
	return st


static func open_sides(n: int, drawn: PackedByteArray, b: int) -> int:
	var left := 0
	for s in box_edges(n)[b]:
		if drawn[s] == 0:
			left += 1
	return left


## Corridors: unsown fields with at most two open sides, joined through those sides.
## Each is {boxes: Array[int], loop: bool}. Opening one gives it away.
static func lanes(n: int, drawn: PackedByteArray) -> Array:
	var open := PackedByteArray()
	open.resize(n * n)
	for b in n * n:
		open[b] = open_sides(n, drawn, b)
	var seen := {}
	var out: Array = []
	for start in n * n:
		if seen.has(start) or open[start] == 0 or open[start] > 2:
			continue
		var group: Array = [start]
		seen[start] = true
		var i := 0
		var inner := 0
		var loop := true
		while i < group.size():
			var b: int = group[i]
			i += 1
			loop = loop and open[b] == 2
			for s in box_edges(n)[b]:
				if drawn[s] != 0:
					continue
				var linked := false
				for q in edge_boxes(n)[s]:
					if q != b and open[q] <= 2:
						linked = true
						if not seen.has(q):
							seen[q] = true
							group.append(q)
				if linked:
					inner += 1
				else:
					loop = false
		out.append({"boxes": group, "loop": loop and inner == 2 * group.size() and group.size() >= 4})
	return out


## How many fields the other side could close in a row if `e` were planted now.
static func gives(n: int, drawn: PackedByteArray, e: int) -> int:
	var d := drawn.duplicate()
	d[e] = 1
	return _sweep(n, d, edge_boxes(n)[e])


## The fewest fields a lane gives away, whichever of its hedges opens it. This can be more
## than the lane itself: closing it may bring a neighbouring field down to one side. For a
## lane that is already open, the fields that can be closed now.
static func lane_gives(n: int, drawn: PackedByteArray, boxes: Array) -> int:
	if boxes.any(func(b: int) -> bool: return open_sides(n, drawn, b) == 1):
		return _sweep(n, drawn.duplicate(), boxes)
	var least := n * n
	for b in boxes:
		for s in box_edges(n)[b]:
			if drawn[s] == 0:
				least = mini(least, gives(n, drawn, s))
	return least


## The board after every field that can be closed has been closed.
static func swept(n: int, drawn: PackedByteArray) -> PackedByteArray:
	var d := drawn.duplicate()
	_sweep(n, d, range(n * n))
	return d


## Closes fields in `d` starting from `from` until none is one hedge short; returns how many.
static func _sweep(n: int, d: PackedByteArray, from: Array) -> int:
	var queue := from.duplicate()
	var total := 0
	while not queue.is_empty():
		var b: int = queue.pop_back()
		if open_sides(n, d, b) != 1:
			continue
		total += 1
		for s in box_edges(n)[b]:
			if d[s] == 0:
				d[s] = 1
				for q in edge_boxes(n)[s]:
					if q != b:
						if open_sides(n, d, q) == 0:
							total += 1
						queue.append(q)
	return total
