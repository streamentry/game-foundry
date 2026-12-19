extends RefCounted
## The computer. Easy: takes a win, blocks a loss, otherwise a seeded random column.
## Medium: negamax to depth 4. Hard: alpha-beta to depth 7. Both search on 49-bit
## bitboards (7 bits per column: 6 cells and a guard bit) and are fully deterministic:
## equal scores go to the column nearest the middle.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")

## Level names are source keys: translate at the point of display (I18n.t).
const LEVEL_NAMES := ["Easy", "Medium", "Hard"]
const DEPTHS := [0, 4, 7]
const ORDER := [3, 2, 4, 1, 5, 0, 6]
const WIN := 10000
const BOTTOM := (1 << 0) | (1 << 7) | (1 << 14) | (1 << 21) | (1 << 28) | (1 << 35) | (1 << 42)
const BOARD := BOTTOM * 63
const CENTER := 63 << 21
const NEAR_CENTER := (63 << 14) | (63 << 28)
## Hint sentences by reason, filled with `%` from R.phrase() columns. Each stays at or
## under 18 words, so a translation pass can wrap them one by one.
const REASONS := {
	"win": "Play %s. It completes four in a row and wins.",
	"block": "Play %s. It stops the other player from making four.",
	"double": "Play %s. It makes two places to win at once.",
	"avoid": "Play %s, not %s: that lets them win.",
	"line": "Play %s. It builds a line of %d that can grow to four.",
	"lost": "Play %s. Every column is risky now; this one risks least.",
	"middle": "Play %s. It holds the middle, where most lines of four pass.",
	"safe": "Play %s. It gives the other player no quick win.",
}


# ── bitboards ───────────────────────────────────────────────────────────────
static func _bot(c: int) -> int:
	return 1 << (7 * c)


static func _top(c: int) -> int:
	return 1 << (7 * c + 5)


static func _col(c: int) -> int:
	return 63 << (7 * c)


## [position of the player to move, mask of all discs, discs played] from a rules state.
static func bits(st: Dictionary) -> Array:
	var pos := 0
	var mask := 0
	var grid: Array = st["grid"]
	var me: int = st["turn"]
	for r in R.ROWS:
		for c in R.COLS:
			var v: int = grid[r * R.COLS + c]
			if v == 0:
				continue
			var bit := 1 << (7 * c + (R.ROWS - 1 - r))
			mask |= bit
			if v == me:
				pos |= bit
	return [pos, mask, (st["moves"] as Array).size()]


static func align(p: int) -> bool:
	var m := p & (p >> 7)
	if (m & (m >> 14)) != 0:
		return true
	m = p & (p >> 6)
	if (m & (m >> 12)) != 0:
		return true
	m = p & (p >> 8)
	if (m & (m >> 16)) != 0:
		return true
	m = p & (p >> 1)
	return (m & (m >> 2)) != 0


## Empty cells that would complete four for the owner of `p`.
static func win_cells(p: int, mask: int) -> int:
	var r := (p << 1) & (p << 2) & (p << 3)
	var q := (p << 7) & (p << 14)
	r |= q & (p << 21)
	r |= q & (p >> 7)
	q = (p >> 7) & (p >> 14)
	r |= q & (p << 7)
	r |= q & (p >> 21)
	q = (p << 6) & (p << 12)
	r |= q & (p << 18)
	r |= q & (p >> 6)
	q = (p >> 6) & (p >> 12)
	r |= q & (p << 6)
	r |= q & (p >> 18)
	q = (p << 8) & (p << 16)
	r |= q & (p << 24)
	r |= q & (p >> 8)
	q = (p >> 8) & (p >> 16)
	r |= q & (p << 8)
	r |= q & (p >> 24)
	return r & (BOARD ^ mask)


static func _pop(x: int) -> int:
	var n := 0
	while x != 0:
		x &= x - 1
		n += 1
	return n


static func _eval(pos: int, mask: int) -> int:
	var opp := pos ^ mask
	var threats := _pop(win_cells(pos, mask)) - _pop(win_cells(opp, mask))
	var middle := (_pop(pos & CENTER) - _pop(opp & CENTER)) * 3 + (_pop(pos & NEAR_CENTER) - _pop(opp & NEAR_CENTER))
	return threats * 7 + middle


## Score for the player to move (positive is good for them).
static func _negamax(pos: int, mask: int, n: int, depth: int, alpha: int, beta: int) -> int:
	if n >= R.CELLS:
		return 0
	for c in ORDER:
		if (mask & _top(c)) == 0 and align(pos | ((mask + _bot(c)) & _col(c))):
			return WIN - n
	if depth <= 0:
		return _eval(pos, mask)
	var best := -WIN
	for c in ORDER:
		if (mask & _top(c)) != 0:
			continue
		var s := -_negamax(pos ^ mask, mask | ((mask + _bot(c)) & _col(c)), n + 1, depth - 1, -beta, -alpha)
		if s > best:
			best = s
			if best > alpha:
				alpha = best
				if alpha >= beta:
					break
	return best


static var _memo := {}


## The best column for the player to move, searching `depth` plies. Results are
## remembered per position (the search is deterministic), so a repeated opening is free.
static func best_col(st: Dictionary, depth: int) -> int:
	var b := bits(st)
	var pos: int = b[0]
	var mask: int = b[1]
	var n: int = b[2]
	var memo_key := "%d_%d_%d" % [pos, mask, depth]
	if _memo.has(memo_key):
		return _memo[memo_key]
	var found := _search(pos, mask, n, depth)
	if _memo.size() > 6000:
		_memo.clear()
	_memo[memo_key] = found
	return found


static func _search(pos: int, mask: int, n: int, depth: int) -> int:
	var best_c := -1
	var best_s := -WIN - 1
	var alpha := -WIN - 1
	for c in ORDER:
		if (mask & _top(c)) != 0:
			continue
		var bit := (mask + _bot(c)) & _col(c)
		var s: int
		if align(pos | bit):
			s = WIN - n
		else:
			s = -_negamax(pos ^ mask, mask | bit, n + 1, depth - 1, -WIN - 1, -alpha)
		if s > best_s:
			best_s = s
			best_c = c
			alpha = maxi(alpha, s)
	return best_c


# ── easy ────────────────────────────────────────────────────────────────────
static func _easy(st: Dictionary) -> int:
	var me: int = st["turn"]
	var wins := R.winning_cols(st, me)
	if not wins.is_empty():
		return wins[0]
	var blocks := R.winning_cols(st, R.other(me))
	if not blocks.is_empty():
		return blocks[0]
	var legal := R.legal_cols(st)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(st["number"]) * 1009 + (st["moves"] as Array).size() * 31 + 7
	return legal[rng.randi_range(0, legal.size() - 1)]


## The computer's column at level 0 (Easy), 1 (Medium) or 2 (Hard).
static func pick(st: Dictionary, level: int) -> int:
	if st["over"]:
		return -1
	var lv := clampi(level, 0, 2)
	if lv == 0:
		return _easy(st)
	return best_col(st, DEPTHS[lv])


# ── hints ───────────────────────────────────────────────────────────────────
## A suggested column for the player to move and why, in one plain sentence.
static func hint(st: Dictionary) -> Dictionary:
	if st["over"]:
		return {"col": -1, "why": ""}
	var col := best_col(st, 6)
	var reason := hint_reason(st, col)
	var template: String = REASONS[reason["key"]]
	return {"col": col, "why": I18n.t(template) % reason["args"]}


## Why playing `col` is good, as a REASONS key and its format arguments. The first
## reason that holds is used, and each sentence is true for the position.
static func hint_reason(st: Dictionary, col: int) -> Dictionary:
	var me: int = st["turn"]
	var other := R.other(me)
	var where := R.phrase(col)
	if col in R.winning_cols(st, me):
		return {"key": "win", "args": [where]}
	if col in R.winning_cols(st, other):
		return {"key": "block", "args": [where]}
	var after := R.drop(st, col)
	var mine := R.copy(after)
	mine["turn"] = me
	if R.winning_cols(mine, me).size() >= 2:
		return {"key": "double", "args": [where]}
	var gives_win := col in R.winning_cols(after, other)
	if not gives_win:
		var x := _avoid_column(st, col)
		if x >= 0:
			return {"key": "avoid", "args": [where, R.phrase(x)]}
	var run := _longest(after["grid"], R.landing_row(st["grid"], col), col, me)
	if run >= 3:
		return {"key": "line", "args": [where, run]}
	if gives_win:
		return {"key": "lost", "args": [where]}
	if col in [2, 3, 4]:
		return {"key": "middle", "args": [where]}
	return {"key": "safe", "args": [where]}


## A column other than `col` where a disc would let the other player win on the very
## next move in that column, nearest the middle first; -1 when there is none.
static func _avoid_column(st: Dictionary, col: int) -> int:
	var other := R.other(st["turn"])
	for x in ORDER:
		if x == col or not R.can_drop(st, x):
			continue
		var after := R.drop(st, x)
		if not after["over"] and x in R.winning_cols(after, other):
			return x
	return -1


static func _longest(grid: Array, r: int, c: int, p: int) -> int:
	var best := 1
	for d in R.DIRS:
		var n := 1
		for s in [1, -1]:
			var rr: int = r + d[0] * s
			var cc: int = c + d[1] * s
			while rr >= 0 and rr < R.ROWS and cc >= 0 and cc < R.COLS and grid[rr * R.COLS + cc] == p:
				n += 1
				rr += d[0] * s
				cc += d[1] * s
		best = maxi(best, n)
	return best
