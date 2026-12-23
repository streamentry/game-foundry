extends RefCounted
## The computer's choice and the hint. Pure: same board, level and rng state, same answer.
## It reads only the planted hedges, which both sides can see.
##
## A choice is {edge, kind, count, lane, forced}. `forced` is true when no safe hedge is left
## for the other side afterwards, so what we tell the player about it stays true:
##   take   closes a field            open   gives `count` fields, the least it can
##   safe   gives nothing             leave  leaves `count` fields on purpose to win `lane`
##   any    an unplanned move (gentle level only)

const R = preload("res://scripts/rules.gd")
const LEVELS := ["gentle", "steady", "sharp"]
const EXACT := 12
const CANDIDATES := 10
const PLAYOUTS := 8


static func choose(n: int, drawn: PackedByteArray, level: String, rng: RandomNumberGenerator) -> Dictionary:
	var open: Array = []
	for e in drawn.size():
		if drawn[e] == 0:
			open.append(e)
	if open.is_empty():
		return {}
	match level:
		"gentle":
			if rng.randf() < 0.34:
				var e: int = open[rng.randi() % open.size()]
				return _tag(n, drawn, e, "any")
			return _plain(n, drawn, open, rng)
		"steady":
			return _plain(n, drawn, open, rng)
	return _sharp(n, drawn, open, rng)


static func hint(n: int, drawn: PackedByteArray) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	return choose(n, drawn, "sharp", rng)


static func _tag(n: int, drawn: PackedByteArray, e: int, kind: String = "") -> Dictionary:
	var won := R.closes(n, drawn, e).size()
	if won > 0:
		return {"edge": e, "kind": "take", "count": won, "lane": 0, "forced": false}
	var given := R.gives(n, drawn, e)
	if kind == "":
		kind = "safe" if given == 0 else "open"
	return {"edge": e, "kind": kind, "count": given, "lane": 0, "forced": kind == "open" and safe_left(n, drawn).is_empty()}


## Takes what is open, then a safe hedge, then the smallest gift.
static func _plain(n: int, drawn: PackedByteArray, open: Array, rng: RandomNumberGenerator) -> Dictionary:
	for e in open:
		if not R.closes(n, drawn, e).is_empty():
			return _tag(n, drawn, e)
	var safe := _safe(n, drawn, open)
	if not safe.is_empty():
		return _tag(n, drawn, safe[rng.randi() % safe.size()])
	var best := -1
	var least := 1 << 20
	for e in open:
		var g := R.gives(n, drawn, e)
		if g < least:
			least = g
			best = e
	return _tag(n, drawn, best)


static func _safe(n: int, drawn: PackedByteArray, open: Array) -> Array:
	return open.filter(func(e: int) -> bool:
		return R.edge_boxes(n)[e].all(func(b: int) -> bool: return R.open_sides(n, drawn, b) > 2))


static func _sharp(n: int, drawn: PackedByteArray, open: Array, rng: RandomNumberGenerator) -> Dictionary:
	if open.size() <= EXACT:
		return _exact_choice(n, drawn, open)
	var runs := _runs(n, drawn)
	if not runs.is_empty():
		return _take_or_leave(n, drawn, runs)
	var safe := _safe(n, drawn, open)
	if not safe.is_empty():
		return _best_safe(n, drawn, safe, rng)
	return _open_lane(n, drawn)


# ── exhaustive endgame ──────────────────────────────────────────────────────
## Best margin for the side to move, for every subset of the open edges.
static func solve(n: int, drawn: PackedByteArray, open: Array) -> PackedInt32Array:
	var masks := _masks(n, drawn, open)
	var table := PackedInt32Array()
	table.resize(1 << open.size())
	for m in range(1, table.size()):
		var best := -1000
		for i in open.size():
			if m & (1 << i) == 0:
				continue
			var rest := m & ~(1 << i)
			var won := 0
			for bm in masks[i]:
				if bm & rest == 0:
					won += 1
			best = maxi(best, won + table[rest] if won > 0 else -table[rest])
		table[m] = best
	return table


## Per open edge: the open-side masks of the fields beside it.
static func _masks(n: int, drawn: PackedByteArray, open: Array) -> Array:
	var at := {}
	for i in open.size():
		at[open[i]] = i
	return open.map(func(e: int) -> Array:
		return R.edge_boxes(n)[e].map(func(b: int) -> int:
			var m := 0
			for s in R.box_edges(n)[b]:
				if drawn[s] == 0:
					m |= 1 << int(at[s])
			return m))


static func _exact_choice(n: int, drawn: PackedByteArray, open: Array) -> Dictionary:
	var table := solve(n, drawn, open)
	var full := table.size() - 1
	var could_take := false
	var picks: Array = []
	for i in open.size():
		var won := R.closes(n, drawn, open[i]).size()
		could_take = could_take or won > 0
		var rest := full & ~(1 << i)
		var value := won + table[rest] if won > 0 else -table[rest]
		if value == table[full]:
			picks.append(_tag(n, drawn, open[i]))
	# Equal value: take first, then give the fewest, so the reason stays easy to follow.
	picks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a) < _rank(b))
	var pick: Dictionary = picks[0]
	if could_take and pick["kind"] != "take":
		return _leave(n, drawn, pick["edge"])
	return pick


static func _rank(p: Dictionary) -> int:
	return -1 if p["kind"] == "take" else int(p["count"])


## Open hedges that give nothing away.
static func safe_left(n: int, drawn: PackedByteArray) -> Array:
	return _safe(n, drawn, range(drawn.size()).filter(func(e: int) -> bool: return drawn[e] == 0))


# ── lanes ───────────────────────────────────────────────────────────────────
## Describes planting `e` instead of closing a field that could be closed.
static func _leave(n: int, drawn: PackedByteArray, e: int) -> Dictionary:
	var after := drawn.duplicate()
	after[e] = 1
	var rest := R.swept(n, after)
	var next := 0
	for l in R.lanes(n, rest):
		var size := R.lane_gives(n, rest, l["boxes"])
		next = size if next == 0 else mini(next, size)
	return {"edge": e, "kind": "leave", "count": left_open(n, after).size(), "lane": next,
		"forced": rest.count(0) > 0 and safe_left(n, rest).is_empty()}


## Fields that can be closed now, one after another.
static func left_open(n: int, drawn: PackedByteArray) -> Array:
	var rest := R.swept(n, drawn)
	return range(n * n).filter(func(b: int) -> bool:
		return R.open_sides(n, drawn, b) > 0 and R.open_sides(n, rest, b) == 0)


## The last hedge left fields that could have been closed: describe it, else {}.
static func gift_of(st: Dictionary) -> Dictionary:
	if st["log"].is_empty():
		return {}
	var e: int = st["log"][-1]
	var before: PackedByteArray = st["drawn"].duplicate()
	before[e] = 0
	if not R.closes(st["n"], before, e).is_empty() or left_open(st["n"], before).is_empty():
		return {}
	return _leave(st["n"], before, e)


## Lanes that can be closed right now, each walked from an end with one open side.
## {path: fields in order, exit: the edge past the last field or -1 when it is closed off}
static func _runs(n: int, drawn: PackedByteArray) -> Array:
	var out: Array = []
	var seen := {}
	for start in n * n:
		if seen.has(start) or R.open_sides(n, drawn, start) != 1:
			continue
		var path: Array = [start]
		seen[start] = true
		var came := -1
		var exit := -1
		while true:
			var b: int = path[-1]
			var way := -1
			for s in R.box_edges(n)[b]:
				if drawn[s] == 0 and s != came:
					way = s
			if way == -1:
				break
			var beyond := -1
			for q in R.edge_boxes(n)[way]:
				if q != b:
					beyond = q
			if beyond == -1 or R.open_sides(n, drawn, beyond) > 2:
				exit = way
				break
			came = way
			path.append(beyond)
			seen[beyond] = true
		out.append({"path": path, "exit": exit})
	return out


## Value for the side that must move when only these lanes are left: it opens the
## smallest first, and the taker keeps control when that is worth the fields it leaves.
static func opener_value(groups: Array) -> int:
	var order := groups.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _cost(a) > _cost(b))
	var v := 0
	for g in order:
		var size: int = g["boxes"].size()
		var take := size + v
		if g["loop"]:
			take = maxi(take, size - 8 - v)
		elif size > 2:
			take = maxi(take, size - 4 - v)
		v = -take
	return v


static func _cost(g: Dictionary) -> int:
	return int(g["boxes"].size()) * 2 + (1 if g["loop"] else 0)


static func _take_or_leave(n: int, drawn: PackedByteArray, runs: Array) -> Dictionary:
	var clean := drawn.duplicate()
	for r in runs:
		for b in r["path"]:
			for s in R.box_edges(n)[b]:
				clean[s] = 1
	var open: Array = range(clean.size()).filter(func(e: int) -> bool: return clean[e] == 0)
	var keep: Dictionary = {}
	# Leaving fields only pays when no safe hedge remains: then someone must open a lane.
	if not open.is_empty() and _safe(n, clean, open).is_empty():
		var rest := opener_value(R.lanes(n, clean))
		for r in runs:
			var size: int = r["path"].size()
			if r["exit"] >= 0 and size >= 2 and -4 - rest > rest:
				keep = {"run": r, "stop": 2}
				break
			if r["exit"] < 0 and size >= 4 and -8 - rest > rest and keep.is_empty():
				keep = {"run": r, "stop": 4}
	for r in runs:
		if not keep.is_empty() and r == keep["run"]:
			continue
		return _tag(n, drawn, _end_edge(n, drawn, r["path"][0]))
	var path: Array = keep["run"]["path"]
	if path.size() > int(keep["stop"]):
		return _tag(n, drawn, _end_edge(n, drawn, path[0]))
	if int(keep["stop"]) == 2:
		return _leave(n, drawn, keep["run"]["exit"])
	for s in R.box_edges(n)[path[1]]:
		if drawn[s] == 0 and path[2] in R.edge_boxes(n)[s]:
			return _leave(n, drawn, s)
	return _tag(n, drawn, _end_edge(n, drawn, path[0]))


static func _end_edge(n: int, drawn: PackedByteArray, b: int) -> int:
	for s in R.box_edges(n)[b]:
		if drawn[s] == 0:
			return s
	return -1


## Nothing is safe: open the lane that costs least. A lane of two is opened through its
## middle, so the other side cannot hand it back.
static func _open_lane(n: int, drawn: PackedByteArray) -> Dictionary:
	var groups := R.lanes(n, drawn)
	groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _cost(a) < _cost(b))
	var boxes: Array = groups[0]["boxes"]
	var pick := -1
	for b in boxes:
		for s in R.box_edges(n)[b]:
			if drawn[s] != 0:
				continue
			var inner: bool = R.edge_boxes(n)[s].size() == 2 and R.edge_boxes(n)[s].all(func(q: int) -> bool: return q in boxes)
			if pick == -1 or inner:
				pick = s
	return _tag(n, drawn, pick)


## While safe hedges remain the fight is over who runs out first. Play each candidate
## out with random safe hedges and value the lanes that are left.
static func _best_safe(n: int, drawn: PackedByteArray, safe: Array, rng: RandomNumberGenerator) -> Dictionary:
	var pool := _shuffled(safe, rng)
	if pool.size() > 3 * n * n / 2:
		return _tag(n, drawn, pool[0])  # too early for lanes to have a shape
	var best: int = pool[0]
	var best_value := -INF
	for e in pool.slice(0, CANDIDATES):
		var total := 0.0
		for _p in PLAYOUTS:
			total += _playout(n, drawn, e, safe, rng)
		if total > best_value:
			best_value = total
			best = e
	return _tag(n, drawn, best)


static func _playout(n: int, drawn: PackedByteArray, first: int, safe: Array, rng: RandomNumberGenerator) -> int:
	var d := drawn.duplicate()
	var sides := PackedByteArray()
	sides.resize(n * n)
	for b in n * n:
		sides[b] = 4 - R.open_sides(n, d, b)
	var touching := R.edge_boxes(n)
	var planted := 0
	# A hedge that stops being safe never becomes safe again, so one pass is enough.
	for e in [first] + _shuffled(safe, rng):
		if d[e] != 0:
			continue
		var ok := true
		for b in touching[e]:
			ok = ok and sides[b] < 2
		if ok:
			d[e] = 1
			planted += 1
			for b in touching[e]:
				sides[b] += 1
	var v := opener_value(R.lanes(n, d))
	return v if planted % 2 == 0 else -v


static func _shuffled(items: Array, rng: RandomNumberGenerator) -> Array:
	var out := items.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out
