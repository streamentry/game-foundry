extends RefCounted
## Mill problems: 48 positions in four chapters where pale (side 0, moves first, flying on)
## can close a mill in two or three turns whatever dark does. Exactly one first step works.
## The data block is written by tools/make_problems.py; the solver below is pure (no UI, no
## autoload) and works on rules.gd states. See docs/improvements/ideas-20261226-1804.md, idea 1.
##
## Board values follow rules.gd: 0 empty, 1 pale, 2 dark. A step is a rules.gd step code.

const R = preload("res://scripts/rules.gd")
const CHAPTERS := ["Placing", "Moving", "Flying", "Three turns"]
const PER_CHAPTER := 12
const PALE := 1
const DARK := 2
const MAX_STEPS := 20  # the longest saved problem log that is accepted

# BEGIN GENERATED PROBLEMS (tools/make_problems.py)
const LIST := [
	{"b": "000200020021100100000000", "h": [6, 6], "n": 2, "s": 14},  # 00 Placing
	{"b": "000002100120002100000000", "h": [6, 6], "n": 2, "s": 7},  # 01 Placing
	{"b": "000200002001001020000010", "h": [6, 6], "n": 2, "s": 12},  # 02 Placing
	{"b": "001120010000200102000002", "h": [5, 5], "n": 2, "s": 0},  # 03 Placing
	{"b": "002210000010200100010002", "h": [5, 5], "n": 2, "s": 8},  # 04 Placing
	{"b": "000100000010000012200020", "h": [6, 6], "n": 2, "s": 11},  # 05 Placing
	{"b": "000120000000001000200120", "h": [6, 6], "n": 2, "s": 13},  # 06 Placing
	{"b": "002000000200121000000001", "h": [6, 6], "n": 2, "s": 15},  # 07 Placing
	{"b": "000010200201000000200001", "h": [6, 6], "n": 2, "s": 3},  # 08 Placing
	{"b": "001000000020000101020002", "h": [6, 6], "n": 2, "s": 1},  # 09 Placing
	{"b": "001002020102100000000000", "h": [6, 6], "n": 2, "s": 1},  # 10 Placing
	{"b": "010200001000010200200000", "h": [6, 6], "n": 2, "s": 9},  # 11 Placing
	{"b": "101020100010200222000000", "h": [0, 0], "n": 2, "s": 349},  # 12 Moving
	{"b": "101000121000020022100201", "h": [0, 0], "n": 2, "s": 301},  # 13 Moving
	{"b": "000102012120001000110022", "h": [0, 0], "n": 2, "s": 567},  # 14 Moving
	{"b": "200001100020002002001120", "h": [0, 0], "n": 2, "s": 233},  # 15 Moving
	{"b": "220000101000002110202000", "h": [0, 0], "n": 2, "s": 251},  # 16 Moving
	{"b": "011200022012210000100120", "h": [0, 0], "n": 2, "s": 349},  # 17 Moving
	{"b": "200001102200200100020102", "h": [0, 0], "n": 2, "s": 233},  # 18 Moving
	{"b": "002101001000110020002210", "h": [0, 0], "n": 2, "s": 307},  # 19 Moving
	{"b": "021221200011200121100020", "h": [0, 0], "n": 2, "s": 517},  # 20 Moving
	{"b": "020120000100110000021020", "h": [0, 0], "n": 2, "s": 183},  # 21 Moving
	{"b": "020120020101021000200001", "h": [0, 0], "n": 2, "s": 667},  # 22 Moving
	{"b": "100200200121002112102000", "h": [0, 0], "n": 2, "s": 107},  # 23 Moving
	{"b": "000200000000112222000221", "h": [0, 0], "n": 2, "s": 423},  # 24 Flying
	{"b": "201222120000000002100200", "h": [0, 0], "n": 2, "s": 168},  # 25 Flying
	{"b": "000122000122120020000000", "h": [0, 0], "n": 2, "s": 189},  # 26 Flying
	{"b": "002000000001210220020021", "h": [0, 0], "n": 2, "s": 385},  # 27 Flying
	{"b": "021200001220000200102000", "h": [0, 0], "n": 2, "s": 165},  # 28 Flying
	{"b": "210020100200120002000020", "h": [0, 0], "n": 2, "s": 254},  # 29 Flying
	{"b": "000001022020200100201022", "h": [0, 0], "n": 2, "s": 586},  # 30 Flying
	{"b": "020200000220020101201020", "h": [0, 0], "n": 2, "s": 603},  # 31 Flying
	{"b": "020200200011200200020201", "h": [0, 0], "n": 2, "s": 362},  # 32 Flying
	{"b": "200120020102000000212200", "h": [0, 0], "n": 2, "s": 182},  # 33 Flying
	{"b": "200200001000000202122201", "h": [0, 0], "n": 2, "s": 661},  # 34 Flying
	{"b": "200000002000001001221200", "h": [0, 0], "n": 2, "s": 521},  # 35 Flying
	{"b": "200200020001022200011120", "h": [0, 0], "n": 3, "s": 574},  # 36 Three turns
	{"b": "010020000202021001000010", "h": [0, 0], "n": 3, "s": 451},  # 37 Three turns
	{"b": "010002102200000000200101", "h": [0, 0], "n": 3, "s": 667},  # 38 Three turns
	{"b": "000012000221000210201202", "h": [0, 0], "n": 3, "s": 599},  # 39 Three turns
	{"b": "000021112112022012200001", "h": [0, 0], "n": 3, "s": 667},  # 40 Three turns
	{"b": "200100100112002201102012", "h": [0, 0], "n": 3, "s": 174},  # 41 Three turns
	{"b": "000000010212020002100100", "h": [5, 5], "n": 3, "s": 20},  # 42 Three turns
	{"b": "020000000100001020100020", "h": [6, 6], "n": 3, "s": 8},  # 43 Three turns
	{"b": "020010000000120021200010", "h": [5, 5], "n": 3, "s": 11},  # 44 Three turns
	{"b": "200000020200010100010000", "h": [6, 6], "n": 3, "s": 14},  # 45 Three turns
	{"b": "001002120010010220100020", "h": [4, 4], "n": 3, "s": 12},  # 46 Three turns
	{"b": "000000220100010010020000", "h": [6, 6], "n": 3, "s": 17},  # 47 Three turns
]
# END GENERATED PROBLEMS

static var _ready := false
static var _through: Array = []


static func _build() -> void:
	if _ready:
		return
	_ready = true
	for p in R.N:
		var lines: Array = []
		for line in R.lines_at(p):
			lines.append(PackedInt32Array(line))
		_through.append(lines)


static func count() -> int:
	return LIST.size()


## The position of problem i, with pale to move.
static func start(i: int) -> Dictionary:
	var row: Dictionary = LIST[i]
	var text: String = row["b"]
	var board: Array = []
	for p in R.N:
		board.append(text.substr(p, 1).to_int())
	return R.position(board, 0, row["h"], true)


## Pale turns still to play in problem i, counting the current one. A finished turn is a
## pale step that is not a take; a take still to be made keeps its turn open.
static func turns_left(i: int, st: Dictionary) -> int:
	var done := 0
	for k in st["by"].size():
		if st["by"][k] == 0 and R.kind(st["log"][k]) != "take":
			done += 1
	if st["taking"] and st["turn"] == 0:
		done -= 1
	return int(LIST[i]["n"]) - done


## The position after `moves` from problem i, or {} when a step is not legal or there are
## too many. Saved problem logs are checked with this.
static func replay(i: int, moves: Variant) -> Dictionary:
	if i < 0 or i >= count() or not moves is Array or moves.size() > MAX_STEPS:
		return {}
	var st := start(i)
	for m in moves:
		if not (m is int or m is float) or float(m) != floorf(float(m)):
			return {}
		var next := R.play(st, int(m))
		if next["log"].size() == st["log"].size():
			return {}
		st = next
	# A saved problem never stops between dark's mill and its take.
	return {} if st["taking"] and st["turn"] == 1 else st


# ── solver ──────────────────────────────────────────────────────────────────
# Each helper works on a PackedByteArray board and two hand counts. Dark replies are
# always full turns: a step, plus a take when the step closes a mill.

static func _board(st: Dictionary) -> PackedByteArray:
	return PackedByteArray(st["board"])


static func _count(b: PackedByteArray, who: int) -> int:
	var total := 0
	for v in b:
		if v == who:
			total += 1
	return total


static func _to(code: int) -> int:
	return code if code < R.N else (code - 100) % R.N


static func _steps(b: PackedByteArray, who: int, hand: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if hand > 0:
		for p in R.N:
			if b[p] == 0:
				out.append(p)
		return out
	var flying := _count(b, who) == 3
	for a in R.N:
		if b[a] != who:
			continue
		var targets: Array = range(R.N) if flying else R.adjacent(a)
		for p in targets:
			if b[p] == 0:
				out.append(R.move_code(a, p))
	return out


## True when the step closes a mill for `who`, judged on the board before the step.
static func _closes(b: PackedByteArray, who: int, code: int) -> bool:
	var to := _to(code)
	var src := (code - 100) / R.N if code >= R.N else -1
	for line in _through[to]:
		var full := true
		for q in line:
			if q != to and (b[q] != who or q == src):
				full = false
				break
		if full:
			return true
	return false


static func _apply(b: PackedByteArray, who: int, code: int) -> PackedByteArray:
	var out := b.duplicate()
	if code >= R.N:
		out[(code - 100) / R.N] = 0
		out[(code - 100) % R.N] = who
	else:
		out[code] = who
	return out


static func _in_mill(b: PackedByteArray, p: int) -> bool:
	var who := b[p]
	if who == 0:
		return false
	for line in _through[p]:
		if b[line[0]] == who and b[line[1]] == who and b[line[2]] == who:
			return true
	return false


## Pale stones dark may take: those outside mills, or all of them when every one is in one.
static func _takeable(b: PackedByteArray) -> Array:
	var free: Array = []
	var every: Array = []
	for p in R.N:
		if b[p] == PALE:
			every.append(p)
			if not _in_mill(b, p):
				free.append(p)
	return free if not free.is_empty() else every


## Pale to move: can pale close a mill within n turns, whatever dark does?
static func _force(b: PackedByteArray, hp: int, hd: int, n: int) -> bool:
	if n <= 0:
		return false
	if _count(b, PALE) + hp < 3 or _count(b, DARK) + hd < 3:
		return false
	var moves := _steps(b, PALE, hp)
	if moves.is_empty():
		return false
	for code in moves:
		if _closes(b, PALE, code):
			return true
	if n == 1:
		return false
	for code in moves:
		if _keeps_quiet(b, hp, hd, code, n):
			return true
	return false


## After a pale step that closes no mill: does every dark reply leave pale able to force
## within n - 1 turns? A dark side with no reply has lost the game, so the step fails.
static func _keeps_quiet(b: PackedByteArray, hp: int, hd: int, code: int, n: int) -> bool:
	var nb := _apply(b, PALE, code)
	var nhp := hp - 1 if code < R.N else hp
	var dark_moves := _steps(nb, DARK, hd)
	if dark_moves.is_empty():
		return false
	for dc in dark_moves:
		var db := _apply(nb, DARK, dc)
		var dhd := hd - 1 if dc < R.N else hd
		if _closes(nb, DARK, dc):
			var takes := _takeable(db)
			if not takes.is_empty():
				for t in takes:
					var tb := db.duplicate()
					tb[t] = 0
					if not _force(tb, nhp, dhd, n - 1):
						return false
				continue
		if not _force(db, nhp, dhd, n - 1):
			return false
	return true


## Every full dark turn from b: [step, take or -1, board after, dark hand after].
static func _dark_replies(b: PackedByteArray, hd: int) -> Array:
	var out: Array = []
	for dc in _steps(b, DARK, hd):
		var db := _apply(b, DARK, dc)
		var dhd := hd - 1 if dc < R.N else hd
		if _closes(b, DARK, dc):
			var takes := _takeable(db)
			if not takes.is_empty():
				for t in takes:
					var tb := db.duplicate()
					tb[t] = 0
					out.append([dc, 1000 + t, tb, dhd])
				continue
		out.append([dc, -1, db, dhd])
	return out


static func _threat_points(b: PackedByteArray, hp: int) -> Array:
	var out: Array = []
	for code in _steps(b, PALE, hp):
		if _closes(b, PALE, code):
			out.append(_to(code))
	return out


static func _closing_count(b: PackedByteArray, hp: int) -> int:
	var total := 0
	for code in _steps(b, PALE, hp):
		if _closes(b, PALE, code):
			total += 1
	return total


static func _less(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] != b[i]:
			return a[i] < b[i]
	return false


## Pale to move in st: can pale close a mill within n turns (this one included), whatever
## dark does? A position with no legal step, or one that ends the game, is false.
static func can_force(st: Dictionary, n: int) -> bool:
	_build()
	return _force(_board(st), int(st["hand"][0]), int(st["hand"][1]), n)


## Pale to move in st, playing `step`: true when the step closes a mill now, or when it is
## legal, does not end the game, and after every complete dark reply can_force(.., n - 1).
static func keeps(st: Dictionary, step: int, n: int) -> bool:
	_build()
	var b := _board(st)
	var hp := int(st["hand"][0])
	var hd := int(st["hand"][1])
	if not _steps(b, PALE, hp).has(step):
		return false
	if _closes(b, PALE, step):
		return true
	return _keeps_quiet(b, hp, hd, step, n)


## Dark to move in st (after a pale step). n_left is the number of pale turns left after
## this dark turn. Returns the full dark turn as step codes: [step] or [step, take]. A
## refuting reply is preferred, one landing where pale was about to close a mill first;
## then the lowest codes. Without a refutation, the reply that leaves pale the fewest closing
## steps next turn. Returns [] when dark has no reply (the game is over).
static func reply(st: Dictionary, n_left: int) -> Array:
	_build()
	var b := _board(st)
	var hp := int(st["hand"][0])
	var hd := int(st["hand"][1])
	var threats := _threat_points(b, hp)
	var best_key: Array = []
	var best: Array = []
	for r in _dark_replies(b, hd):
		var key: Array
		if not _force(r[2], hp, r[3], n_left):
			var on_threat := 0 if threats.has(_to(r[0])) else 1
			key = [on_threat, 0, r[0], r[1]]
		else:
			key = [2, _closing_count(r[2], hp), r[0], r[1]]
		if best_key.is_empty() or _less(key, best_key):
			best_key = key
			best = [r[0], r[1]]
	if best.is_empty():
		return []
	return [best[0]] if best[1] == -1 else [best[0], best[1]]


## Dark to move in st: can dark stop pale from closing a mill within n_left turns? True as
## well when dark has no reply at all, because the game then ends.
static func refuted(st: Dictionary, n_left: int) -> bool:
	_build()
	var b := _board(st)
	var hp := int(st["hand"][0])
	var replies := _dark_replies(b, int(st["hand"][1]))
	if replies.is_empty():
		return true
	for r in replies:
		if not _force(r[2], hp, r[3], n_left):
			return true
	return false
