extends RefCounted
## Made by Hand: pure, immutable rules. Static functions only, no Node access.
## A state is a JSON-safe Dictionary (ints, strings, bools, arrays, dicts).
## apply_move() and undo() never change their input; they return new data.

const VERSION: int = 1
const SIZE: int = 4
const CELLS: int = 16
const MAX_REAL_TIER: int = 7
const MAX_SLOP_TIER: int = 3
const SLOP_EVERY: int = 3
const SKETCH_PERCENT: int = 90
const BAIT_PENALTY: int = -20
const EJECT_BONUS: int = 30
const RNG_FALLBACK: int = 0x2545F491
const DIRECTIONS: Array = ["left", "right", "up", "down"]
const KINDS: Array = ["real", "slop", "bait", "bloat"]
const REAL_NAMES: Array = ["Sketch", "Zine", "Mixtape", "Short Film", "Indie Film", "Exhibition", "Masterpiece"]
const STATE_KEYS: Array = ["version", "seed", "board", "score", "moves", "rng", "over", "history"]
const SNAPSHOT_KEYS: Array = ["board", "score", "moves", "rng", "over"]


## Starts a run. options.start_tiles (default 2) sets how many real tiles open the board.
static func new_game(seed: int, options: Dictionary = {}) -> Dictionary:
	var rng: int = seed & 0xFFFFFFFF
	if rng == 0:
		rng = RNG_FALLBACK
	var board: Array = empty_board()
	for i in range(clampi(int(options.get("start_tiles", 2)), 0, CELLS)):
		var placed: Dictionary = spawn(board, rng, false)
		board = placed["board"]
		rng = int(placed["rng"])
	var state: Dictionary = {
		"version": VERSION,
		"seed": seed & 0xFFFFFFFF,
		"board": board,
		"score": 0,
		"moves": 0,
		"rng": rng,
		"over": false,
		"history": [],
	}
	state["over"] = not has_legal_move(board)
	return state


## One swipe. Returns {state, changed, gained, events}. A move that changes
## nothing returns an identical copy with changed=false and spawns nothing.
## Only a changing move advances the move counter and the Slop cadence.
static func apply_move(state: Dictionary, dir: String) -> Dictionary:
	if bool(state.get("over", false)) or not DIRECTIONS.has(dir):
		return _unchanged(state)
	var slid: Dictionary = slide_board(state["board"], dir)
	if same_board(slid["board"], state["board"]):
		return _unchanged(state)
	var moves: int = int(state["moves"]) + 1
	var placed: Dictionary = spawn(slid["board"], int(state["rng"]), moves % SLOP_EVERY == 0)
	var history: Array = state["history"].duplicate()
	history.append(snapshot(state))
	var next: Dictionary = {
		"version": VERSION,
		"seed": state["seed"],
		"board": placed["board"],
		"score": int(state["score"]) + int(slid["gain"]),
		"moves": moves,
		"rng": int(placed["rng"]),
		"over": false,
		"history": history,
	}
	next["over"] = not has_legal_move(next["board"])
	return {"state": next, "changed": true, "gained": int(slid["gain"]), "events": slid["events"]}


## Restores the state before the last changing move, including the RNG.
static func undo(state: Dictionary) -> Dictionary:
	var history: Array = state["history"]
	if history.is_empty():
		return state.duplicate(true)
	var prev: Dictionary = history[history.size() - 1]
	return {
		"version": VERSION,
		"seed": state["seed"],
		"board": (prev["board"] as Array).duplicate(true),
		"score": prev["score"],
		"moves": prev["moves"],
		"rng": prev["rng"],
		"over": prev["over"],
		"history": history.slice(0, history.size() - 1),
	}


static func snapshot(state: Dictionary) -> Dictionary:
	return {
		"board": (state["board"] as Array).duplicate(true),
		"score": state["score"],
		"moves": state["moves"],
		"rng": state["rng"],
		"over": state["over"],
	}


static func has_legal_move(board: Array) -> bool:
	for dir in DIRECTIONS:
		if not same_board(slide_board(board, dir)["board"], board):
			return true
	return false


## Pure slide with no spawn. Returns {board, gain, events}; events are
## {type: merge|bait|bloat|eject, cell: index}.
static func slide_board(board: Array, dir: String) -> Dictionary:
	var result: Array = board.duplicate(true)
	var gained: int = 0
	var events: Array = []
	for k in range(SIZE):
		var cells: Array = _line(dir, k)
		var src: Array = []
		for cell in cells:
			src.append(board[cell])
		var lead: Variant = src[0]
		if lead != null and lead["kind"] == "bloat":
			src[0] = null
			gained += EJECT_BONUS
			events.append({"type": "eject", "cell": cells[0]})
		var placed: Dictionary = _compact(src)
		for pos in range(SIZE):
			result[cells[pos]] = placed["tiles"][pos]
		gained += int(placed["gain"])
		for event in placed["events"]:
			events.append({"type": event["type"], "cell": cells[int(event["pos"])]})
	return {"board": result, "gain": gained, "events": events}


## Places one tile in a random empty cell. A Slop copies a tier 1-3 chosen with
## weight 1 + (real tiles of that tier on the board). Returns {board, rng}.
static func spawn(board: Array, rng: int, use_slop: bool) -> Dictionary:
	var cells: Array = empty_cells(board)
	if cells.is_empty():
		return {"board": board.duplicate(true), "rng": rng}
	var pick: Array = _roll(rng, cells.size())
	var cell: int = int(cells[pick[0]])
	var roll_rng: int = int(pick[1])
	var tile: Dictionary
	if use_slop:
		var mimic: Array = _pick_mimic(board, roll_rng)
		tile = make_tile("slop", int(mimic[0]))
		roll_rng = int(mimic[1])
	else:
		var choice: Array = _roll(roll_rng, 100)
		tile = make_tile("real", 1 if int(choice[0]) < SKETCH_PERCENT else 2)
		roll_rng = int(choice[1])
	var next_board: Array = board.duplicate(true)
	next_board[cell] = tile
	return {"board": next_board, "rng": roll_rng}


static func empty_board() -> Array:
	var board: Array = []
	board.resize(CELLS)
	board.fill(null)
	return board


static func empty_cells(board: Array) -> Array:
	var cells: Array = []
	for i in range(board.size()):
		if board[i] == null:
			cells.append(i)
	return cells


static func make_tile(kind: String, tier: int) -> Dictionary:
	return {"kind": kind, "tier": tier}


static func same_tile(a: Variant, b: Variant) -> bool:
	if a == null or b == null:
		return a == b
	return a["kind"] == b["kind"] and int(a["tier"]) == int(b["tier"])


static func same_board(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if not same_tile(a[i], b[i]):
			return false
	return true


## Points for a real tile of this tier: 2^tier.
static func value(tier: int) -> int:
	return 1 << tier


static func real_name(tier: int) -> String:
	return REAL_NAMES[clampi(tier, 1, MAX_REAL_TIER) - 1]


## Changing moves left until the next Slop spawn (1 means the next changing move).
static func moves_until_slop(moves: int) -> int:
	return SLOP_EVERY - (moves % SLOP_EVERY)


## Converts integral JSON floats back to ints, recursively. Other values pass through.
static func normalize(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			var f: float = value
			if is_finite(f) and floorf(f) == f and absf(f) < 1e15:
				return int(f)
			return value
		TYPE_ARRAY:
			var out: Array = []
			for item in value:
				out.append(normalize(item))
			return out
		TYPE_DICTIONARY:
			var dict: Dictionary = {}
			for key in value:
				dict[key] = normalize(value[key])
			return dict
		_:
			return value


## Strict structural check. deep=true also checks every history snapshot.
static func valid_state(state: Variant, deep: bool = true) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var s: Dictionary = state
	for key in STATE_KEYS:
		if not s.has(key):
			return false
	if not _int_in(s["version"], VERSION, VERSION):
		return false
	if not _int_in(s["seed"], 0, 0xFFFFFFFF) or not _int_in(s["score"], -1000000000, 1000000000):
		return false
	if not _int_in(s["moves"], 0, 1000000000) or not _int_in(s["rng"], 1, 0xFFFFFFFF):
		return false
	if typeof(s["over"]) != TYPE_BOOL or typeof(s["history"]) != TYPE_ARRAY:
		return false
	if not valid_board(s["board"]):
		return false
	if bool(s["over"]) != (not has_legal_move(s["board"])):
		return false
	if deep:
		for snap in s["history"]:
			if not _valid_snapshot(snap):
				return false
	return true


static func valid_board(board: Variant) -> bool:
	if typeof(board) != TYPE_ARRAY or (board as Array).size() != CELLS:
		return false
	for tile in board:
		if tile != null and not valid_tile(tile):
			return false
	return true


static func valid_tile(tile: Variant) -> bool:
	if typeof(tile) != TYPE_DICTIONARY:
		return false
	var t: Dictionary = tile
	if t.size() != 2 or not t.has("kind") or not t.has("tier"):
		return false
	if not KINDS.has(t["kind"]) or typeof(t["tier"]) != TYPE_INT:
		return false
	var tier: int = t["tier"]
	if t["kind"] == "real":
		return tier >= 1 and tier <= MAX_REAL_TIER
	return tier >= 1 and tier <= MAX_SLOP_TIER


# ---- internals -------------------------------------------------------------

static func _unchanged(state: Dictionary) -> Dictionary:
	return {"state": state.duplicate(true), "changed": false, "gained": 0, "events": []}


static func _valid_snapshot(snap: Variant) -> bool:
	if typeof(snap) != TYPE_DICTIONARY:
		return false
	var s: Dictionary = snap
	for key in SNAPSHOT_KEYS:
		if not s.has(key):
			return false
	return valid_board(s["board"]) and _int_in(s["score"], -1000000000, 1000000000) \
		and _int_in(s["moves"], 0, 1000000000) and _int_in(s["rng"], 1, 0xFFFFFFFF) \
		and typeof(s["over"]) == TYPE_BOOL


static func _int_in(value: Variant, low: int, high: int) -> bool:
	return typeof(value) == TYPE_INT and int(value) >= low and int(value) <= high


static func _xorshift32(value: int) -> int:
	var x: int = value & 0xFFFFFFFF
	if x == 0:
		x = RNG_FALLBACK
	x = x ^ ((x << 13) & 0xFFFFFFFF)
	x = x ^ (x >> 17)
	x = x ^ ((x << 5) & 0xFFFFFFFF)
	return x & 0xFFFFFFFF


static func xorshift32(value: int) -> int:
	return _xorshift32(value)


## Returns [index in 0..count-1, next rng]. count must be positive.
static func _roll(rng: int, count: int) -> Array:
	var next: int = _xorshift32(rng)
	return [next % count, next]


## Returns [tier, next rng].
static func _pick_mimic(board: Array, rng: int) -> Array:
	var weights: Array = []
	var total: int = 0
	for tier in range(1, MAX_SLOP_TIER + 1):
		var weight: int = 1 + _count_real(board, tier)
		weights.append(weight)
		total += weight
	var pick: Array = _roll(rng, total)
	var target: int = int(pick[0])
	for i in range(weights.size()):
		target -= int(weights[i])
		if target < 0:
			return [i + 1, int(pick[1])]
	return [MAX_SLOP_TIER, int(pick[1])]


static func _count_real(board: Array, tier: int) -> int:
	var count: int = 0
	for tile in board:
		if tile != null and tile["kind"] == "real" and int(tile["tier"]) == tier:
			count += 1
	return count


## Cell indices of line k, ordered from the leading edge toward the trailing edge.
static func _line(dir: String, k: int) -> Array:
	var cells: Array = []
	match dir:
		"left":
			for c in range(SIZE):
				cells.append(k * SIZE + c)
		"right":
			for c in range(SIZE - 1, -1, -1):
				cells.append(k * SIZE + c)
		"up":
			for r in range(SIZE):
				cells.append(r * SIZE + k)
		_:
			for r in range(SIZE - 1, -1, -1):
				cells.append(r * SIZE + k)
	return cells


## Compacts one line (leading edge first). Each mover fuses at most once per move.
## Bait is fixed in place and blocks everything behind it.
static func _compact(src: Array) -> Dictionary:
	var out: Array = [null, null, null, null]
	var merged: Array = [false, false, false, false]
	var gain: int = 0
	var events: Array = []
	var dest: int = 0
	for i in range(SIZE):
		var tile: Variant = src[i]
		if tile == null:
			continue
		if tile["kind"] == "bait":
			out[i] = (tile as Dictionary).duplicate()
			merged[i] = true
			dest = i + 1
			continue
		if dest > 0 and not merged[dest - 1] and out[dest - 1] != null:
			var fused: Dictionary = _fuse(out[dest - 1], tile)
			if not fused.is_empty():
				out[dest - 1] = fused["tile"]
				merged[dest - 1] = true
				gain += int(fused["gain"])
				events.append({"type": fused["event"], "pos": dest - 1})
				continue
		out[dest] = (tile as Dictionary).duplicate()
		merged[dest] = false
		dest += 1
	return {"tiles": out, "gain": gain, "events": events}


## Result of a mover meeting the tile it would land on. Empty dict means no fusion.
static func _fuse(lead: Dictionary, mover: Dictionary) -> Dictionary:
	var lk: String = lead["kind"]
	var mk: String = mover["kind"]
	var tier: int = int(lead["tier"])
	if lk == "real" and mk == "real":
		if tier == int(mover["tier"]) and tier < MAX_REAL_TIER:
			return {"tile": make_tile("real", tier + 1), "gain": value(tier + 1), "event": "merge"}
		return {}
	if (lk == "real" and mk == "slop") or (lk == "slop" and mk == "real"):
		if tier == int(mover["tier"]):
			return {"tile": make_tile("bait", tier), "gain": BAIT_PENALTY, "event": "bait"}
		return {}
	if lk == "slop" and mk == "slop":
		return {"tile": make_tile("bloat", tier), "gain": 0, "event": "bloat"}
	return {}
