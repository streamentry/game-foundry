extends RefCounted
## Giant movement, combat and Wild Giant spawns. Pure functions over a board
## dictionary that the caller has already copied. No nodes, no scene access.
## Giants are {"r", "c", "power", "wild"}; "r"/"c" is the top-left of a 2x2 footprint.

const Codes = preload("res://scripts/codes.gd")
const Prng = preload("res://scripts/prng.gd")

## Largest valid top-left index for a 2x2 footprint on a 5x5 board.
const LAST_ANCHOR: int = 3


static func cell_index(r: int, c: int) -> int:
	return r * Codes.SIZE + c


static func anchor_for(cell: int) -> Vector2i:
	var r: int = cell / Codes.SIZE
	var c: int = cell % Codes.SIZE
	return Vector2i(mini(r, LAST_ANCHOR), mini(c, LAST_ANCHOR))


static func anchor_ok(r: int, c: int) -> bool:
	return r >= 0 and c >= 0 and r <= LAST_ANCHOR and c <= LAST_ANCHOR


static func footprint(r: int, c: int) -> Array:
	var top: int = cell_index(r, c)
	var below_row: int = top + Codes.SIZE
	return [top, top + 1, below_row, below_row + 1]


## Map of cell index -> index into the giants list, for every giant footprint.
static func occupancy(giants: Array) -> Dictionary:
	var map: Dictionary = {}
	for k in range(giants.size()):
		var g: Dictionary = giants[k]
		for cell in footprint(int(g["r"]), int(g["c"])):
			map[cell] = k
	return map


static func player_index(st: Dictionary) -> int:
	var giants: Array = st["giants"]
	for k in range(giants.size()):
		if not bool((giants[k] as Dictionary)["wild"]):
			return k
	return -1


## Reading-order first cell holding the highest building, or -1 if there are none.
static func highest_building(cells: Array) -> int:
	var best: int = -1
	var best_tier: int = 0
	for i in range(cells.size()):
		var tier: int = int(cells[i])
		if Codes.is_building(tier) and tier > best_tier:
			best = i
			best_tier = tier
	return best


## The two cells a giant enters when it steps in dir (reading order).
static func entering(r: int, c: int, dir: String) -> Array:
	match dir:
		"up":
			return [cell_index(r - 1, c), cell_index(r - 1, c + 1)]
		"down":
			return [cell_index(r + 2, c), cell_index(r + 2, c + 1)]
		"left":
			return [cell_index(r, c - 1), cell_index(r + 1, c - 1)]
		_:
			return [cell_index(r, c + 2), cell_index(r + 1, c + 2)]


## The two cells a giant leaves when it steps in dir (reading order).
static func vacated(r: int, c: int, dir: String) -> Array:
	match dir:
		"up":
			return [cell_index(r + 1, c), cell_index(r + 1, c + 1)]
		"down":
			return [cell_index(r, c), cell_index(r, c + 1)]
		"left":
			return [cell_index(r, c + 1), cell_index(r + 1, c + 1)]
		_:
			return [cell_index(r, c), cell_index(r + 1, c)]


static func _delta(dir: String) -> Vector2i:
	match dir:
		"up":
			return Vector2i(-1, 0)
		"down":
			return Vector2i(1, 0)
		"left":
			return Vector2i(0, -1)
		_:
			return Vector2i(0, 1)


## One giant step. Rubble and other giants block; buildings in the entered cells
## are crushed into Rubble in the vacated cells. Returns true when the giant moved.
static func advance(st: Dictionary, k: int, dir: String, player: bool) -> bool:
	var giants: Array = st["giants"]
	var g: Dictionary = giants[k]
	var r: int = int(g["r"])
	var c: int = int(g["c"])
	var step: Vector2i = _delta(dir)
	if not anchor_ok(r + step.x, c + step.y):
		return false
	var cells: Array = st["cells"]
	var owners: Dictionary = occupancy(giants)
	var enter: Array = entering(r, c, dir)
	for e in enter:
		if int(cells[e]) == Codes.RUBBLE:
			return false
		if owners.has(e) and int(owners[e]) != k:
			return false
	var crushed: Array = []
	var skyscrapers: int = 0
	for e in enter:
		var code: int = int(cells[e])
		if code == Codes.EMPTY:
			continue
		crushed.append(code)
		if code == Codes.SKYSCRAPER:
			skyscrapers += 1
		cells[e] = Codes.EMPTY
	var vac: Array = vacated(r, c, dir)
	for i in range(crushed.size()):
		cells[vac[i]] = Codes.RUBBLE
	g["r"] = r + step.x
	g["c"] = c + step.y
	if player:
		g["power"] = int(g["power"]) + skyscrapers
	return true


## Player Giant steps in the swipe direction, resolving a Wild Giant it touches.
static func step_player(st: Dictionary, dir: String) -> void:
	var k: int = player_index(st)
	if k < 0:
		return
	var giants: Array = st["giants"]
	var g: Dictionary = giants[k]
	var r: int = int(g["r"])
	var c: int = int(g["c"])
	var step: Vector2i = _delta(dir)
	if not anchor_ok(r + step.x, c + step.y):
		return
	var cells: Array = st["cells"]
	var owners: Dictionary = occupancy(giants)
	var hits: Array = []
	for e in entering(r, c, dir):
		if int(cells[e]) == Codes.RUBBLE:
			return
		if owners.has(e) and int(owners[e]) != k and not hits.has(int(owners[e])):
			hits.append(int(owners[e]))
	if hits.size() > 1:
		return
	if hits.size() == 1:
		if not _combat(st, k, int(hits[0])):
			return
		k = player_index(st)
	advance(st, k, dir, true)


## Higher power wins. The winner loses half the loser's power (rounded down).
## Returns true when the player's Giant survived the clash.
static func _combat(st: Dictionary, pk: int, wk: int) -> bool:
	var giants: Array = st["giants"]
	var p: int = int(giants[pk]["power"])
	var w: int = int(giants[wk]["power"])
	if p == w:
		giants[pk]["power"] = maxi(1, p - 1)
		giants[wk]["power"] = maxi(1, w - 1)
		return false
	if p > w:
		giants[pk]["power"] = p - w / 2
		st["score"] = int(st["score"]) + Codes.COMBAT_SCORE_PER_POWER * w
		st["wild_defeated"] = int(st["wild_defeated"]) + 1
		giants.remove_at(wk)
		return true
	giants[wk]["power"] = w - p / 2
	giants.remove_at(pk)
	return false


## Each Wild Giant steps toward the player's highest building, row axis first.
static func step_wilds(st: Dictionary) -> void:
	var target: int = highest_building(st["cells"])
	if target < 0:
		return
	var tr: int = target / Codes.SIZE
	var tc: int = target % Codes.SIZE
	var giants: Array = st["giants"]
	for k in range(giants.size()):
		if not bool((giants[k] as Dictionary)["wild"]):
			continue
		var r: int = int(giants[k]["r"])
		var c: int = int(giants[k]["c"])
		var dir: String = ""
		if tr > r + 1:
			dir = "down"
		elif tr < r:
			dir = "up"
		elif tc > c + 1:
			dir = "right"
		elif tc < c:
			dir = "left"
		if dir != "":
			advance(st, k, dir, false)


## Places a Wild Giant on a random edge anchor whose 2x2 is completely empty.
static func try_spawn_wild(st: Dictionary) -> bool:
	var owners: Dictionary = occupancy(st["giants"])
	var cells: Array = st["cells"]
	var free: Array = []
	for r in range(LAST_ANCHOR + 1):
		for c in range(LAST_ANCHOR + 1):
			if not (r == 0 or c == 0 or r == LAST_ANCHOR or c == LAST_ANCHOR):
				continue
			var clear: bool = true
			for f in footprint(r, c):
				if int(cells[f]) != Codes.EMPTY or owners.has(f):
					clear = false
					break
			if clear:
				free.append(Vector2i(r, c))
	if free.is_empty():
		return false
	var pick: Vector2i = free[Prng.below(st, free.size())]
	(st["giants"] as Array).append({
		"r": pick.x,
		"c": pick.y,
		"power": Codes.START_POWER + int(st["wild_defeated"]),
		"wild": true,
	})
	return true


## Every WILD_EVERY moves after the first hatch a Wild Giant is due. A due giant
## waits (retrying each move) until an edge 2x2 is free.
static func maybe_spawn_wild(st: Dictionary) -> void:
	var hatch: int = int(st["hatch_move"])
	if hatch < 0:
		return
	var since: int = int(st["moves"]) - hatch
	if since > 0 and since % Codes.WILD_EVERY == 0:
		st["wild_due"] = true
	if bool(st["wild_due"]) and try_spawn_wild(st):
		st["wild_due"] = false
