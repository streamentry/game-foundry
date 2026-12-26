extends RefCounted
## King and pawn against king, known exactly. assets/endings/kpk.bin holds every position,
## worked out backwards from the promotions by tools/kpk_table.py and checked move by move
## against rules.gd in tests/test_endings.gd. 0 = not a win for the pawn's side; otherwise
## the number of single moves until the pawn has safely promoted, with best play by both.
##
## Everything here takes and returns ordinary positions of rules.gd, with the pawn on either
## side. Pure logic, no nodes.

const R = preload("res://scripts/rules.gd")
const PATH := "res://assets/endings/kpk.bin"
const SIZE := 393216
## A replay stops here when neither side has got anywhere: long enough to see the point.
const SHOW_MAX := 9

static var _table := PackedByteArray()


static func ready() -> bool:
	if _table.is_empty():
		var raw := FileAccess.get_file_as_bytes(PATH)
		if raw.is_empty():
			push_error("The endings table is missing.")
			return false
		_table = raw.decompress(SIZE, FileAccess.COMPRESSION_DEFLATE)
	return _table.size() == SIZE


## The square of the only pawn, or -1.
static func pawn_sq(pos: Dictionary) -> int:
	var b: PackedInt32Array = pos["b"]
	for sq in 64:
		if absi(b[sq]) == R.PAWN:
			return sq
	return -1


static func pawn_side(pos: Dictionary) -> int:
	var sq := pawn_sq(pos)
	return 0 if sq < 0 else R.colour((pos["b"] as PackedInt32Array)[sq])


## Moves left until the pawn has promoted; 0 when it cannot be forced (or there is no pawn).
static func plies(pos: Dictionary) -> int:
	var p := pawn_sq(pos)
	if p < 0 or not ready():
		return 0
	var ks: PackedInt32Array = pos["ks"]
	var side := pawn_side(pos)
	var own := ks[0] if side == R.WHITE else ks[1]
	var other := ks[1] if side == R.WHITE else ks[0]
	if side == R.BLACK:
		p = p ^ 56
		own = own ^ 56
		other = other ^ 56
	var turn := 0 if int(pos["turn"]) == side else 1
	return _table[(turn * 48 + p - 8) * 4096 + own * 64 + other]


## How good `m` is for the pawn's side: 0 = no win, 1 = the pawn has promoted safely,
## otherwise the moves still needed after it.
static func value_after(pos: Dictionary, m: int) -> int:
	var after := R.apply(pos, m)
	if R.promo_of(m) > 0:
		if R.promo_of(m) != R.QUEEN and R.promo_of(m) != R.ROOK:
			return 0
		if R.is_stalemate(after):
			return 0
		for reply in R.legal_moves(after):
			if R.is_capture(after, reply):
				return 0
		return 1
	return plies(after)


## True when `m` keeps what the puzzle asks for: the win, or the draw.
static func keeps(pos: Dictionary, m: int) -> bool:
	var won := value_after(pos, m) > 0
	return won if int(pos["turn"]) == pawn_side(pos) else not won


static func _dist(a: int, b: int) -> int:
	return maxi(absi((a & 7) - (b & 7)), absi((a >> 3) - (b >> 3)))


static func _king(pos: Dictionary, side: int) -> int:
	return (pos["ks"] as PackedInt32Array)[0 if side == R.WHITE else 1]


## Compares two score lists from left to right.
static func _less(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] != b[i]:
			return a[i] < b[i]
	return false


static func _best(pos: Dictionary, score: Callable) -> int:
	var best := -1
	var low: Array = []
	for m in R.legal_moves(pos):
		var s: Array = score.call(m)
		s.append(m)
		if best < 0 or _less(s, low):
			best = m
			low = s
	return best


## The fastest win for the pawn's side (a queen before a rook), or -1.
static func winning_move(pos: Dictionary) -> int:
	var m := _best(pos, func(mv: int) -> Array:
		var v := value_after(pos, mv)
		return [v if v > 0 else 999, -R.promo_of(mv)])
	return m if m >= 0 and value_after(pos, m) > 0 else -1


## The lone king's best move. Lost: hold out longest, then leave the fewest winning answers.
## Drawn: take the pawn, or stay closest to it on a square that keeps the draw.
static func defend(pos: Dictionary) -> int:
	return _best(pos, func(mv: int) -> Array:
		var after := R.apply(pos, mv)
		var p := pawn_sq(after)
		if p < 0:
			return [0, 0, 0]
		var v := plies(after)
		if v == 0:
			return [1, 0 if facing(after) else 1, _dist(R.to_of(mv), p)]
		var wins := 0
		for w in R.legal_moves(after):
			if R.promo_of(w) in [0, R.QUEEN] and value_after(after, w) > 0:
				wins += 1
		return [1000 - v, wins, _dist(R.to_of(mv), p)])


## The pawn's side in a drawn position: leave the fewest safe answers, do not give the pawn
## away or go round in circles while something else is possible. `seen` holds earlier boards.
static func attack(pos: Dictionary, seen: Dictionary = {}) -> int:
	return _best(pos, func(mv: int) -> Array:
		var after := R.apply(pos, mv)
		if R.promo_of(mv) > 0:
			return [9, 0, 0]
		var kids := R.legal_moves(after)
		var safe := 0
		var taken := 0
		for k in kids:
			if keeps(after, k):
				safe += 1
			if R.is_capture(after, k):
				taken = 1
		var bad := 2 if kids.is_empty() else taken
		if seen.has(board_key(after)):
			bad += 4
		var p := pawn_sq(after)
		var rank := p >> 3 if pawn_side(after) == R.WHITE else 7 - (p >> 3)
		return [bad, safe - (1 if kids.size() > safe else 0), -rank])


## The computer's move in an ending, whichever side it has.
static func reply(pos: Dictionary, seen: Dictionary = {}) -> int:
	if int(pos["turn"]) != pawn_side(pos):
		return defend(pos)
	var win := winning_move(pos) if plies(pos) > 0 else -1
	return win if win >= 0 else attack(pos, seen)


## The move a hint points at: the fastest win, or the safest hold.
static func best(pos: Dictionary) -> int:
	return winning_move(pos) if int(pos["turn"]) == pawn_side(pos) else defend(pos)


static func board_key(pos: Dictionary) -> int:
	var ks: PackedInt32Array = pos["ks"]
	return (ks[0] * 64 + ks[1]) * 64 + maxi(pawn_sq(pos), 0)


## Kings face to face with one square between them ("the opposition").
static func facing(pos: Dictionary) -> bool:
	var ks: PackedInt32Array = pos["ks"]
	return (ks[0] & 7) == (ks[1] & 7) and absi((ks[0] >> 3) - (ks[1] >> 3)) == 2 \
		and (pos["b"] as PackedInt32Array)[(ks[0] + ks[1]) >> 1] == 0


## The pawn gets home on its own, one square at a time, before the lone king can reach its last
## square. Not said while its own king stands in its way.
static func runs_free(pos: Dictionary) -> bool:
	var side := pawn_side(pos)
	var p := pawn_sq(pos)
	if p < 0:
		return false
	var last := (p & 7) + (56 if side == R.WHITE else 0)
	var own := _king(pos, side)
	if (own & 7) == (p & 7) and _in_front(pos, own):
		return false
	var steps := absi((last >> 3) - (p >> 3))
	var head_start := 1 if int(pos["turn"]) != side else 0
	return _dist(_king(pos, -side), last) - head_start > steps


## Ranks between the pawn and its last square.
static func ranks_left(pos: Dictionary) -> int:
	var p := pawn_sq(pos)
	if p < 0:
		return 0
	return 7 - (p >> 3) if pawn_side(pos) == R.WHITE else p >> 3


## One plain sentence on why `m` is right.
static func why(pos: Dictionary, m: int) -> String:
	var after := R.apply(pos, m)
	var side := pawn_side(pos)
	var mine := int(pos["turn"])
	if mine != side:
		if R.is_capture(pos, m):
			return "Take the pawn: without it nobody can win."
		if R.legal_moves(after).is_empty():
			return "Now the other side has no move at all: stalemate, a draw."
		var p := pawn_sq(after)
		var ahead := p + (8 if side == R.WHITE else -8)
		if R.to_of(m) == ahead:
			return "Your king stands right in front of the pawn, so it cannot move."
		if facing(after) and not _pawn_can_move(after):
			return "Kings face to face, and the other one must give way."
		if _dist(R.to_of(m), p) <= 1:
			return "Your king reaches the pawn in time."
		return "From here your king can still stop the pawn."
	if R.promo_of(m) == R.ROOK:
		return "Take a rook: a queen would leave the other king no move, a draw."
	if R.promo_of(m) > 0:
		return "The pawn is home and the new queen is safe."
	var by_pawn := absi((pos["b"] as PackedInt32Array)[R.from_of(m)]) == R.PAWN
	if by_pawn:
		if runs_free(after):
			return "The other king cannot catch the pawn now."
		var up := R.to_of(m) + (8 if side == R.WHITE else -8)
		if R.in_check(after) or _king(after, -side) == up:
			return "Push now: the other king has to step aside."
		return "Push now: the pawn moves closer to home."
	if facing(after):
		return "Kings face to face, and the other one must give way."
	if _in_front(after, _king(after, side)):
		return "The king goes first and clears the road for the pawn."
	if _dist(R.to_of(m), pawn_sq(pos)) < _dist(R.from_of(m), pawn_sq(pos)):
		return "Your king steps up to help the pawn."
	return "This square keeps the win."


static func _pawn_can_move(pos: Dictionary) -> bool:
	var p := pawn_sq(pos)
	for m in R.legal_moves(pos):
		if R.from_of(m) == p:
			return true
	return false


## The move that takes a piece, or -1.
static func _taking(pos: Dictionary) -> int:
	for m in R.legal_moves(pos):
		if R.is_capture(pos, m):
			return m
	return -1


static func _in_front(pos: Dictionary, king: int) -> bool:
	var p := pawn_sq(pos)
	return (king >> 3) > (p >> 3) if pawn_side(pos) == R.WHITE else (king >> 3) < (p >> 3)


## One short line on what a wrong move `m` gave away.
static func slip(pos: Dictionary, m: int) -> String:
	var after := R.apply(pos, m)
	var side := pawn_side(pos)
	if int(pos["turn"]) == side:
		if R.is_stalemate(after):
			return "No move left for the other side: a draw."
		if R.promo_of(m) > 0:
			return "Now the other king takes your new queen."
		var r := defend(after)
		if r >= 0 and R.is_capture(after, r):
			return "Now the other king takes your pawn."
		if r >= 0 and facing(R.apply(after, r)):
			return "Now the other king stands face to face. A draw."
		if absi((pos["b"] as PackedInt32Array)[R.from_of(m)]) == R.PAWN:
			return "Too soon for the pawn. It is a draw now."
		return "The win is gone. It is a draw now."
	if runs_free(after):
		return "The pawn runs, and your king is too far."
	var w := winning_move(after)
	if w >= 0 and facing(R.apply(after, w)):
		return "Now your king must give way to the pawn."
	return "That lets the pawn through."


## What happens after a wrong move, played out by both sides: {moves, text}.
static func refute(after: Dictionary) -> Dictionary:
	var moves := PackedInt32Array()
	if pawn_sq(after) < 0:  # the pawn was promoted where the king can take it, or into stalemate
		var take := _taking(after)
		if take < 0:
			return {"moves": moves, "text": "No move left: a draw."}
		moves.append(take)
		return {"moves": moves, "text": "The new queen is gone: a draw."}
	var seen := {}
	var pos := after
	var lost_for_pawn := plies(after) == 0
	while moves.size() < SHOW_MAX * (2 if not lost_for_pawn else 1):
		if R.legal_moves(pos).is_empty():
			return {"moves": moves, "text": "No move left: a draw."}
		seen[board_key(pos)] = true
		var m := reply(pos, seen)
		var taken := R.is_capture(pos, m)
		moves.append(m)
		pos = R.apply(pos, m)
		if taken:
			return {"moves": moves, "text": "The pawn is gone: a draw."}
		if R.promo_of(m) > 0:
			return {"moves": moves, "text": "The pawn gets home."}
	return {"moves": moves, "text": "The king holds the road: a draw." if lost_for_pawn else "The pawn cannot be stopped."}
