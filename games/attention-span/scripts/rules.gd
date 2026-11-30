extends RefCounted
## Pure rules for Attention Span (GF-109). Static functions only, no Node access.
## State is a plain Dictionary of JSON-safe values:
##   {"rng": int, "pace": "standard"|"gentle", "board": Array[16], "score": int,
##    "moves": int, "over": bool}
## Board cells are null (empty) or {"kind": "tile"|"doom", "tier": int, "timer": int}.
## apply_move never changes its input: it deep-copies first, so Undo can keep old
## dictionaries as they are.

const SIZE: int = 4
const CAP: int = 8
const FOCUS_MIN: int = 5
const NOISE_MAX: int = 3
const THREAD: int = 4
const CLEAR_POINTS: int = 25
const CLIP_PERCENT: int = 90
const MASK32: int = 0xFFFFFFFF
const DEFAULT_SEED: int = 0x9E3779B9
const DIRECTIONS: Array = ["left", "right", "up", "down"]
const PACES: Array = ["standard", "gentle"]
## Gentle is the default: on Standard even a greedy simulated player rarely
## reached a focus tile (decision log, 2026-11-29). Players can still pick Standard.
const DEFAULT_PACE: String = "gentle"
const COUNTDOWN: Dictionary = {"standard": 4, "gentle": 6}
## Index is the tier. Index 0 is the dead block.
const TIER_NAMES: Array = ["Doomscroll", "Clip", "Meme", "Hot Take", "Thread",
	"Essay", "Book", "Long Read", "Deep Focus"]


static func countdown(pace: String) -> int:
	return int(COUNTDOWN.get(pace, COUNTDOWN[DEFAULT_PACE]))


static func tier_name(tier: int) -> String:
	return str(TIER_NAMES[clampi(tier, 0, CAP)])


static func is_focus(cell: Variant) -> bool:
	return cell != null and str((cell as Dictionary)["kind"]) == "tile" \
		and int((cell as Dictionary)["tier"]) >= FOCUS_MIN


static func neighbours(i: int) -> Array:
	var r: int = i / SIZE
	var c: int = i % SIZE
	var out: Array = []
	if r > 0:
		out.append(i - SIZE)
	if r < SIZE - 1:
		out.append(i + SIZE)
	if c > 0:
		out.append(i - 1)
	if c < SIZE - 1:
		out.append(i + 1)
	return out


## Noise tiles (tier 1-3) that a focus tile currently pauses.
static func aura_cells(board: Array) -> Array:
	var out: Array = []
	for i in board.size():
		if _kind_at(board, i) != "tile" or _tier_at(board, i) > NOISE_MAX:
			continue
		for n in neighbours(i):
			if is_focus(board[n]):
				out.append(i)
				break
	return out


## Noise tiles that became paused by a move: in the after-board's pause set but not
## the before-board's. Used to pulse the neighbours a new focus tile has just paused.
static func newly_paused(before: Array, after: Array) -> Array:
	var was: Array = aura_cells(before)
	var out: Array = []
	for i in aura_cells(after):
		if not was.has(i):
			out.append(i)
	return out


## Today's board: one fixed seed per calendar date, the same for every device.
## Pure arithmetic on the date, so tests can check it without the clock.
static func daily_seed(year: int, month: int, day: int) -> int:
	var key: int = year * 10000 + month * 100 + day
	return (key * 2654435761) & MASK32


static func new_game(seed_value: int, options: Dictionary = {}) -> Dictionary:
	var pace: String = str(options.get("pace", DEFAULT_PACE))
	if not PACES.has(pace):
		pace = DEFAULT_PACE
	var s: Dictionary = {"rng": _seed_word(seed_value), "pace": pace,
		"board": _empty_board(), "score": 0, "moves": 0, "over": false}
	_spawn(s)
	_spawn(s)
	s["over"] = not has_move(s["board"], pace)
	return s


## Returns {"state": new_state, "changed": bool}. A move that changes nothing
## returns an unchanged copy with changed=false and spawns nothing.
static func apply_move(state: Dictionary, dir: String) -> Dictionary:
	var s: Dictionary = state.duplicate(true)
	if bool(s["over"]) or not DIRECTIONS.has(dir):
		return {"state": s, "changed": false}
	var pace: String = str(s["pace"])
	var slid: Dictionary = _slide_board(s["board"], dir, pace)
	if not bool(slid["changed"]):
		return {"state": s, "changed": false}
	var board: Array = slid["board"]
	var created: Array = slid["created"]
	s["score"] = int(s["score"]) + int(slid["points"])
	s["score"] = int(s["score"]) + _clear_doom(board, created)
	_decrement(board, created)
	_rot(board)
	s["board"] = board
	s["moves"] = int(s["moves"]) + 1
	_spawn(s)
	s["over"] = not has_move(s["board"], pace)
	return {"state": s, "changed": true}


static func has_move(board: Array, pace: String) -> bool:
	for dir in DIRECTIONS:
		if bool(_slide_board(board, dir, pace)["changed"]):
			return true
	return false


## Strict check of a fully normalised state (numbers already ints).
static func valid_state(s: Dictionary) -> bool:
	if not (_is_int(s.get("rng", null), 1, MASK32) and _is_int(s.get("score", null), 0, 1 << 40)
			and _is_int(s.get("moves", null), 0, 1 << 40)):
		return false
	var pace: Variant = s.get("pace", null)
	if typeof(pace) != TYPE_STRING or not PACES.has(pace):
		return false
	if typeof(s.get("over", null)) != TYPE_BOOL:
		return false
	var board: Variant = s.get("board", null)
	if typeof(board) != TYPE_ARRAY or (board as Array).size() != SIZE * SIZE:
		return false
	for cell in board:
		if not _valid_cell(cell, str(pace)):
			return false
	return bool(s["over"]) == (not has_move(board, str(pace)))


static func _valid_cell(c: Variant, pace: String) -> bool:
	if c == null:
		return true
	if typeof(c) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = c
	if not (d.has("kind") and d.has("tier") and d.has("timer")):
		return false
	var tier: Variant = d["tier"]
	var timer: Variant = d["timer"]
	if typeof(timer) != TYPE_INT:
		return false
	if d["kind"] == "doom":
		return _is_int(tier, 0, 0) and _is_int(timer, 0, 0)
	if d["kind"] != "tile" or not _is_int(tier, 1, CAP):
		return false
	if int(tier) <= NOISE_MAX:
		return _is_int(timer, 1, countdown(pace))
	return _is_int(timer, 0, 0)


static func _is_int(v: Variant, lo: int, hi: int) -> bool:
	return typeof(v) == TYPE_INT and int(v) >= lo and int(v) <= hi


static func _seed_word(seed_value: int) -> int:
	var word: int = seed_value & MASK32
	if word == 0:
		word = DEFAULT_SEED
	return word


## xorshift32. Returns the next 32-bit word and never yields zero from non-zero.
static func _xorshift(x: int) -> int:
	var v: int = (x ^ ((x << 13) & MASK32)) & MASK32
	v = v ^ (v >> 17)
	v = (v ^ ((v << 5) & MASK32)) & MASK32
	return v


## Mutates s["rng"]; callers pass their own copy.
static func _roll(s: Dictionary, n: int) -> int:
	var word: int = _xorshift(int(s["rng"]))
	s["rng"] = word
	return word % n


static func _empty_board() -> Array:
	var b: Array = []
	for i in SIZE * SIZE:
		b.append(null)
	return b


static func _tile(tier: int, pace: String) -> Dictionary:
	var timer: int = countdown(pace) if tier <= NOISE_MAX else 0
	return {"kind": "tile", "tier": tier, "timer": timer}


static func _doom() -> Dictionary:
	return {"kind": "doom", "tier": 0, "timer": 0}


static func _kind_at(board: Array, i: int) -> String:
	var cell: Variant = board[i]
	if cell == null:
		return ""
	return str((cell as Dictionary)["kind"])


static func _tier_at(board: Array, i: int) -> int:
	var cell: Variant = board[i]
	if cell == null:
		return 0
	return int((cell as Dictionary)["tier"])


static func _value(tier: int) -> int:
	return 1 << tier


static func _spawn(s: Dictionary) -> void:
	var board: Array = s["board"]
	var empty: Array = []
	for i in board.size():
		if board[i] == null:
			empty.append(i)
	if empty.is_empty():
		return
	var spot: int = int(empty[_roll(s, empty.size())])
	var tier: int = 1 if _roll(s, 100) < CLIP_PERCENT else 2
	board[spot] = _tile(tier, str(s["pace"]))


static func _line_indices(dir: String, k: int) -> Array:
	var out: Array = []
	for j in SIZE:
		match dir:
			"left":
				out.append(k * SIZE + j)
			"right":
				out.append(k * SIZE + (SIZE - 1 - j))
			"up":
				out.append(j * SIZE + k)
			_:
				out.append((SIZE - 1 - j) * SIZE + k)
	return out


## One line ordered from the leading edge. Doomscroll is a fixed wall that splits
## the line into independent segments. Each tile merges at most once per move.
static func _slide_line(vals: Array, pace: String) -> Dictionary:
	var out: Array = [null, null, null, null]
	var created: Array = []
	var points: int = 0
	var write: int = 0
	var last: int = -1
	for j in SIZE:
		var v: Variant = vals[j]
		if v == null:
			continue
		var tile: Dictionary = v
		if str(tile["kind"]) == "doom":
			out[j] = tile
			write = j + 1
			last = -1
		elif last >= 0 and int((out[last] as Dictionary)["tier"]) == int(tile["tier"]) \
				and int(tile["tier"]) < CAP:
			var merged: int = int(tile["tier"]) + 1
			out[last] = _tile(merged, pace)
			created.append(last)
			points += _value(merged)
			last = -1
		else:
			out[write] = tile
			last = write
			write += 1
	return {"vals": out, "created": created, "points": points}


static func _slide_board(board: Array, dir: String, pace: String) -> Dictionary:
	var next: Array = board.duplicate()
	var created: Array = []
	var points: int = 0
	for k in SIZE:
		var idx: Array = _line_indices(dir, k)
		var vals: Array = []
		for i in idx:
			vals.append(board[i])
		var res: Dictionary = _slide_line(vals, pace)
		var out: Array = res["vals"]
		for j in SIZE:
			next[idx[j]] = out[j]
		for c in res["created"]:
			created.append(idx[int(c)])
		points += int(res["points"])
	return {"board": next, "created": created, "points": points, "changed": next != board}


## Clears Doomscroll orthogonally beside each newly created focus tile.
static func _clear_doom(board: Array, created: Array) -> int:
	var hit: Dictionary = {}
	for i in created:
		if _tier_at(board, int(i)) >= FOCUS_MIN:
			for n in neighbours(int(i)):
				if _kind_at(board, n) == "doom":
					hit[n] = true
	for n in hit.keys():
		board[int(n)] = null
	return hit.size() * CLEAR_POINTS


## Noise countdown: skips tiles created this move and tiles beside a focus tile.
static func _decrement(board: Array, created: Array) -> void:
	var aura: Array = aura_cells(board)
	for i in board.size():
		if _kind_at(board, i) != "tile" or _tier_at(board, i) > NOISE_MAX:
			continue
		if created.has(i) or aura.has(i):
			continue
		var t: Dictionary = board[i]
		t["timer"] = int(t["timer"]) - 1


static func _rot(board: Array) -> void:
	for i in board.size():
		if _kind_at(board, i) != "tile" or _tier_at(board, i) > NOISE_MAX:
			continue
		var t: Dictionary = board[i]
		if int(t["timer"]) <= 0:
			board[i] = _doom()
