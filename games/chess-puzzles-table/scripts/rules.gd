extends RefCounted
## Chess rules for Chess Puzzles Table: positions, legal moves, check and mate, plus the
## small solvers that prove every puzzle (mate in N, and a material search for forks).
## Pure logic, no scene needed. Written for this game from the public rules of chess.
##
## Squares are 0..63 with a1 = 0, h1 = 7, a8 = 56. White pieces are positive, black negative:
## 1 pawn, 2 knight, 3 bishop, 4 rook, 5 queen, 6 king. A move is an int:
## from | to << 6 | promotion << 12 (promotion is 2..5, or 0).
## A position is a Dictionary {b, turn, castle, ep, ks, half, full} and is never changed in
## place: apply() returns a new one.

const WHITE := 1
const BLACK := -1
const PAWN := 1
const KNIGHT := 2
const BISHOP := 3
const ROOK := 4
const QUEEN := 5
const KING := 6
const VALUE := [0, 1, 3, 3, 5, 9, 0]
const NAMES := ["", "pawn", "knight", "bishop", "rook", "queen", "king"]
const LETTERS := ["", "P", "N", "B", "R", "Q", "K"]
const START_FEN := "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
const INF := 100000
const MATE := 10000

const _DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const _KNIGHT_D := [Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, -1), Vector2i(1, -2),
	Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, 2)]

static var _rays: Array = []
static var _knight: Array = []
static var _king: Array = []


static func _tables() -> void:
	if not _rays.is_empty():
		return
	for sq in 64:
		var f := sq & 7
		var r := sq >> 3
		var rays: Array = []
		for d in _DIRS:
			var ray := PackedInt32Array()
			var x: int = f + d.x
			var y: int = r + d.y
			while x >= 0 and x < 8 and y >= 0 and y < 8:
				ray.append(y * 8 + x)
				x += d.x
				y += d.y
			rays.append(ray)
		_rays.append(rays)
		var kn := PackedInt32Array()
		for d in _KNIGHT_D:
			var x: int = f + d.x
			var y: int = r + d.y
			if x >= 0 and x < 8 and y >= 0 and y < 8:
				kn.append(y * 8 + x)
		_knight.append(kn)
		var kg := PackedInt32Array()
		for d in _DIRS:
			var x: int = f + d.x
			var y: int = r + d.y
			if x >= 0 and x < 8 and y >= 0 and y < 8:
				kg.append(y * 8 + x)
		_king.append(kg)


# ── squares and moves ───────────────────────────────────────────────────────
static func sq_name(sq: int) -> String:
	return "%s%d" % ["abcdefgh"[sq & 7], (sq >> 3) + 1]


static func parse_sq(s: String) -> int:
	if s.length() != 2:
		return -1
	var f := "abcdefgh".find(s[0])
	var r := "12345678".find(s[1])
	return -1 if f < 0 or r < 0 else r * 8 + f


static func mv(from: int, to: int, promo: int = 0) -> int:
	return from | (to << 6) | (promo << 12)


static func from_of(m: int) -> int:
	return m & 63


static func to_of(m: int) -> int:
	return (m >> 6) & 63


static func promo_of(m: int) -> int:
	return (m >> 12) & 7


static func move_str(m: int) -> String:
	var s := sq_name(from_of(m)) + sq_name(to_of(m))
	var p := promo_of(m)
	return s + ("  nbrq"[p] if p > 0 else "").strip_edges()


static func parse_move(s: String) -> int:
	if s.length() < 4:
		return -1
	var a := parse_sq(s.substr(0, 2))
	var b := parse_sq(s.substr(2, 2))
	if a < 0 or b < 0:
		return -1
	var promo := 0
	if s.length() > 4:
		promo = "  nbrq".find(s[4])
		if promo < 2:
			return -1
	return mv(a, b, promo)


static func kind(p: int) -> int:
	return absi(p)


static func colour(p: int) -> int:
	return 0 if p == 0 else (1 if p > 0 else -1)


# ── positions ───────────────────────────────────────────────────────────────
static func from_fen(fen: String) -> Dictionary:
	var parts := fen.strip_edges().split(" ", false)
	if parts.size() < 2:
		return {}
	var b := PackedInt32Array()
	b.resize(64)
	var ks := PackedInt32Array([-1, -1])
	var rows := parts[0].split("/")
	if rows.size() != 8:
		return {}
	for i in 8:
		var r := 7 - i
		var f := 0
		for ch in rows[i]:
			if ch.is_valid_int():
				f += int(ch)
				continue
			var idx := "PNBRQK".find(ch.to_upper())
			if idx < 0 or f > 7:
				return {}
			var p := (idx + 1) * (1 if ch == ch.to_upper() else -1)
			b[r * 8 + f] = p
			if absi(p) == KING:
				ks[0 if p > 0 else 1] = r * 8 + f
			f += 1
		if f != 8:
			return {}
	var castle := 0
	if parts.size() > 2:
		for ch in parts[2]:
			castle |= {"K": 1, "Q": 2, "k": 4, "q": 8}.get(ch, 0)
	var ep := -1
	if parts.size() > 3 and parts[3] != "-":
		ep = parse_sq(parts[3])
	return {"b": b, "turn": WHITE if parts[1] == "w" else BLACK, "castle": castle, "ep": ep, "ks": ks,
		"half": int(parts[4]) if parts.size() > 4 else 0, "full": int(parts[5]) if parts.size() > 5 else 1}


static func to_fen(pos: Dictionary) -> String:
	var b: PackedInt32Array = pos["b"]
	var rows: Array[String] = []
	for r in range(7, -1, -1):
		var s := ""
		var empty := 0
		for f in 8:
			var p := b[r * 8 + f]
			if p == 0:
				empty += 1
				continue
			if empty > 0:
				s += str(empty)
				empty = 0
			var ch: String = LETTERS[absi(p)]
			s += ch if p > 0 else ch.to_lower()
		if empty > 0:
			s += str(empty)
		rows.append(s)
	var c := ""
	for pair in [[1, "K"], [2, "Q"], [4, "k"], [8, "q"]]:
		if int(pos["castle"]) & pair[0] != 0:
			c += pair[1]
	return "%s %s %s %s %d %d" % ["/".join(rows), "w" if pos["turn"] == WHITE else "b", c if c != "" else "-",
		sq_name(pos["ep"]) if int(pos["ep"]) >= 0 else "-", pos["half"], pos["full"]]


## The same position seen from the other side: ranks flipped, colours swapped.
static func mirror(pos: Dictionary) -> Dictionary:
	var b: PackedInt32Array = pos["b"]
	var n := PackedInt32Array()
	n.resize(64)
	for sq in 64:
		n[(7 - (sq >> 3)) * 8 + (sq & 7)] = -b[sq]
	var ks: PackedInt32Array = pos["ks"]
	var c: int = pos["castle"]
	var ep: int = pos["ep"]
	return {"b": n, "turn": -int(pos["turn"]), "castle": ((c & 3) << 2) | ((c >> 2) & 3),
		"ep": -1 if ep < 0 else mirror_sq(ep), "ks": PackedInt32Array([mirror_sq(ks[1]), mirror_sq(ks[0])]),
		"half": pos["half"], "full": pos["full"]}


static func mirror_sq(sq: int) -> int:
	return (7 - (sq >> 3)) * 8 + (sq & 7)


static func mirror_move(m: int) -> int:
	return mv(mirror_sq(from_of(m)), mirror_sq(to_of(m)), promo_of(m))


static func material(b: PackedInt32Array) -> int:
	var total := 0
	for p in b:
		if p > 0:
			total += VALUE[p]
		elif p < 0:
			total -= VALUE[-p]
	return total


## True when the position could arise in a real game's structure: one king each, pawns off the
## back ranks, the side that just moved did not leave its own king in check.
static func is_sane(pos: Dictionary) -> bool:
	if pos.is_empty():
		return false
	var b: PackedInt32Array = pos["b"]
	var kings := [0, 0]
	for sq in 64:
		var p := b[sq]
		if absi(p) == KING:
			kings[0 if p > 0 else 1] += 1
		if absi(p) == PAWN and ((sq >> 3) == 0 or (sq >> 3) == 7):
			return false
	if kings != [1, 1]:
		return false
	var ks: PackedInt32Array = pos["ks"]
	if b[ks[0]] != KING or b[ks[1]] != -KING:
		return false
	var other := 1 if pos["turn"] == WHITE else 0
	return not attacked(b, ks[other], pos["turn"])


# ── attacks and moves ───────────────────────────────────────────────────────
static func attacked(b: PackedInt32Array, sq: int, by: int) -> bool:
	_tables()
	var f := sq & 7
	var r := sq >> 3
	if by == WHITE:
		if r > 0:
			if f > 0 and b[sq - 9] == PAWN:
				return true
			if f < 7 and b[sq - 7] == PAWN:
				return true
	elif r < 7:
		if f > 0 and b[sq + 7] == -PAWN:
			return true
		if f < 7 and b[sq + 9] == -PAWN:
			return true
	var kn := KNIGHT * by
	for t in _knight[sq]:
		if b[t] == kn:
			return true
	var kg := KING * by
	for t in _king[sq]:
		if b[t] == kg:
			return true
	var rook := ROOK * by
	var bishop := BISHOP * by
	var queen := QUEEN * by
	var rays: Array = _rays[sq]
	for d in 8:
		for t in (rays[d] as PackedInt32Array):
			var p := b[t]
			if p != 0:
				if p == queen or (d < 4 and p == rook) or (d >= 4 and p == bishop):
					return true
				break
	return false


static func in_check(pos: Dictionary) -> bool:
	var turn: int = pos["turn"]
	return attacked(pos["b"], (pos["ks"] as PackedInt32Array)[0 if turn == WHITE else 1], -turn)


static func _add_pawn(out: PackedInt32Array, from: int, to: int, promoting: bool) -> void:
	if promoting:
		for pr in [QUEEN, ROOK, BISHOP, KNIGHT]:
			out.append(from | (to << 6) | (pr << 12))
	else:
		out.append(from | (to << 6))


static func pseudo_moves(pos: Dictionary) -> PackedInt32Array:
	_tables()
	var b: PackedInt32Array = pos["b"]
	var turn: int = pos["turn"]
	var ep: int = pos["ep"]
	var out := PackedInt32Array()
	for sq in 64:
		var p := b[sq]
		if p * turn <= 0:
			continue
		var t := absi(p)
		if t == PAWN:
			var f := sq & 7
			var r := sq >> 3
			var fwd := 8 * turn
			var start := 1 if turn == WHITE else 6
			var last := 6 if turn == WHITE else 1
			var to := sq + fwd
			if b[to] == 0:
				_add_pawn(out, sq, to, r == last)
				if r == start and b[to + fwd] == 0:
					out.append(sq | ((to + fwd) << 6))
			for df in [-1, 1]:
				var nf: int = f + df
				if nf < 0 or nf > 7:
					continue
				var tt: int = to + df
				var q := b[tt]
				if q * turn < 0:
					_add_pawn(out, sq, tt, r == last)
				elif tt == ep and q == 0:
					out.append(sq | (tt << 6))
		elif t == KNIGHT or t == KING:
			for tt in (_knight[sq] if t == KNIGHT else _king[sq]):
				if b[tt] * turn <= 0:
					out.append(sq | (tt << 6))
			if t == KING:
				_castles(pos, out)
		else:
			var d0 := 0 if t != BISHOP else 4
			var d1 := 8 if t != ROOK else 4
			var rays: Array = _rays[sq]
			for d in range(d0, d1):
				for tt in (rays[d] as PackedInt32Array):
					var q := b[tt]
					if q * turn > 0:
						break
					out.append(sq | (tt << 6))
					if q != 0:
						break
	return out


static func _castles(pos: Dictionary, out: PackedInt32Array) -> void:
	var b: PackedInt32Array = pos["b"]
	var c: int = pos["castle"]
	if pos["turn"] == WHITE:
		if b[4] != KING:
			return
		if c & 1 != 0 and b[7] == ROOK and b[5] == 0 and b[6] == 0 \
				and not attacked(b, 4, BLACK) and not attacked(b, 5, BLACK) and not attacked(b, 6, BLACK):
			out.append(4 | (6 << 6))
		if c & 2 != 0 and b[0] == ROOK and b[1] == 0 and b[2] == 0 and b[3] == 0 \
				and not attacked(b, 4, BLACK) and not attacked(b, 3, BLACK) and not attacked(b, 2, BLACK):
			out.append(4 | (2 << 6))
	else:
		if b[60] != -KING:
			return
		if c & 4 != 0 and b[63] == -ROOK and b[61] == 0 and b[62] == 0 \
				and not attacked(b, 60, WHITE) and not attacked(b, 61, WHITE) and not attacked(b, 62, WHITE):
			out.append(60 | (62 << 6))
		if c & 8 != 0 and b[56] == -ROOK and b[57] == 0 and b[58] == 0 and b[59] == 0 \
				and not attacked(b, 60, WHITE) and not attacked(b, 59, WHITE) and not attacked(b, 58, WHITE):
			out.append(60 | (58 << 6))


static func apply(pos: Dictionary, m: int) -> Dictionary:
	var from := m & 63
	var to := (m >> 6) & 63
	var promo := (m >> 12) & 7
	var b: PackedInt32Array = (pos["b"] as PackedInt32Array).duplicate()
	var turn: int = pos["turn"]
	var p := b[from]
	var captured := b[to]
	var castle: int = pos["castle"]
	var ep := -1
	var ks: PackedInt32Array = (pos["ks"] as PackedInt32Array).duplicate()
	var t := absi(p)
	b[from] = 0
	if t == PAWN:
		if captured == 0 and (from & 7) != (to & 7):
			b[to - 8 * turn] = 0
		if absi(to - from) == 16:
			ep = (from + to) >> 1
		if promo != 0:
			p = promo * turn
	elif t == KING:
		ks[0 if turn == WHITE else 1] = to
		if absi(to - from) == 2:
			if to > from:
				b[to - 1] = b[to + 1]
				b[to + 1] = 0
			else:
				b[to + 1] = b[to - 2]
				b[to - 2] = 0
	b[to] = p
	if castle != 0:
		for sq in [from, to]:
			match sq:
				4: castle &= ~3
				7: castle &= ~1
				0: castle &= ~2
				60: castle &= ~12
				63: castle &= ~4
				56: castle &= ~8
	var half := 0 if (t == PAWN or captured != 0) else int(pos["half"]) + 1
	return {"b": b, "turn": -turn, "castle": castle, "ep": ep, "ks": ks, "half": half,
		"full": int(pos["full"]) + (1 if turn == BLACK else 0)}


static func legal_moves(pos: Dictionary) -> PackedInt32Array:
	var turn: int = pos["turn"]
	var side := 0 if turn == WHITE else 1
	var out := PackedInt32Array()
	for m in pseudo_moves(pos):
		var q := apply(pos, m)
		if not attacked(q["b"], (q["ks"] as PackedInt32Array)[side], -turn):
			out.append(m)
	return out


static func is_legal(pos: Dictionary, m: int) -> bool:
	return m in legal_moves(pos)


static func has_legal(pos: Dictionary) -> bool:
	var turn: int = pos["turn"]
	var side := 0 if turn == WHITE else 1
	for m in pseudo_moves(pos):
		var q := apply(pos, m)
		if not attacked(q["b"], (q["ks"] as PackedInt32Array)[side], -turn):
			return true
	return false


static func is_checkmate(pos: Dictionary) -> bool:
	return in_check(pos) and not has_legal(pos)


static func is_stalemate(pos: Dictionary) -> bool:
	return not in_check(pos) and not has_legal(pos)


static func perft(pos: Dictionary, depth: int) -> int:
	if depth == 0:
		return 1
	var moves := legal_moves(pos)
	if depth == 1:
		return moves.size()
	var n := 0
	for m in moves:
		n += perft(apply(pos, m), depth - 1)
	return n


static func is_capture(pos: Dictionary, m: int) -> bool:
	var b: PackedInt32Array = pos["b"]
	var to := to_of(m)
	return b[to] != 0 or (absi(b[from_of(m)]) == PAWN and (from_of(m) & 7) != (to & 7))


## Squares a piece on `sq` attacks (the squares it could capture on, own pieces included).
static func attacks_from(b: PackedInt32Array, sq: int) -> PackedInt32Array:
	_tables()
	var p := b[sq]
	var t := absi(p)
	var out := PackedInt32Array()
	var f := sq & 7
	var r := sq >> 3
	if t == PAWN:
		var rr := r + (1 if p > 0 else -1)
		if rr >= 0 and rr < 8:
			if f > 0:
				out.append(rr * 8 + f - 1)
			if f < 7:
				out.append(rr * 8 + f + 1)
	elif t == KNIGHT:
		out.append_array(_knight[sq])
	elif t == KING:
		out.append_array(_king[sq])
	elif t > 0:
		var d0 := 0 if t != BISHOP else 4
		var d1 := 8 if t != ROOK else 4
		var rays: Array = _rays[sq]
		for d in range(d0, d1):
			for tt in (rays[d] as PackedInt32Array):
				out.append(tt)
				if b[tt] != 0:
					break
	return out


# ── mate solver ─────────────────────────────────────────────────────────────
## True if the side to move can force checkmate within n of its own moves.
static func forces_mate(pos: Dictionary, n: int) -> bool:
	if n <= 0:
		return false
	for m in legal_moves(pos):
		if _mate_after(pos, m, n):
			return true
	return false


static func _mate_after(pos: Dictionary, m: int, n: int) -> bool:
	var q := apply(pos, m)
	if n == 1:
		return is_checkmate(q)
	var replies := legal_moves(q)
	if replies.is_empty():
		return in_check(q)
	for r in replies:
		if not forces_mate(apply(q, r), n - 1):
			return false
	return true


## Every legal move that forces mate within n moves.
static func mating_moves(pos: Dictionary, n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for m in legal_moves(pos):
		if _mate_after(pos, m, n):
			out.append(m)
	return out


# ── material search (for forks) ─────────────────────────────────────────────
static func _eval(pos: Dictionary) -> int:
	var s := material(pos["b"])
	return s if pos["turn"] == WHITE else -s


static func _ordered(pos: Dictionary, moves: PackedInt32Array) -> PackedInt32Array:
	var caps := PackedInt32Array()
	var quiet := PackedInt32Array()
	for m in moves:
		if is_capture(pos, m) or promo_of(m) != 0:
			caps.append(m)
		else:
			quiet.append(m)
	caps.append_array(quiet)
	return caps


static func _qsearch(pos: Dictionary, alpha: int, beta: int, ply: int, qd: int) -> int:
	var checked := in_check(pos)
	if checked:
		var moves := legal_moves(pos)
		if moves.is_empty():
			return -MATE + ply
		if qd <= 0:
			return _eval(pos)
		var best := -INF
		for m in _ordered(pos, moves):
			var sc := -_qsearch(apply(pos, m), -beta, -alpha, ply + 1, qd - 1)
			best = maxi(best, sc)
			alpha = maxi(alpha, sc)
			if alpha >= beta:
				break
		return best
	var stand := _eval(pos)
	if stand >= beta:
		return stand
	alpha = maxi(alpha, stand)
	var best2 := stand
	if qd <= 0:
		return stand
	var turn: int = pos["turn"]
	var side := 0 if turn == WHITE else 1
	for m in pseudo_moves(pos):
		if not (is_capture(pos, m) or promo_of(m) == QUEEN):
			continue
		var q := apply(pos, m)
		if attacked(q["b"], (q["ks"] as PackedInt32Array)[side], -turn):
			continue
		var sc := -_qsearch(q, -beta, -alpha, ply + 1, qd - 1)
		best2 = maxi(best2, sc)
		alpha = maxi(alpha, sc)
		if alpha >= beta:
			break
	return best2


## Material score for the side to move after `depth` plies and a capture-only tail.
static func search(pos: Dictionary, depth: int, alpha: int = -INF, beta: int = INF, ply: int = 0) -> int:
	if depth <= 0:
		return _qsearch(pos, alpha, beta, ply, 6)
	var moves := legal_moves(pos)
	if moves.is_empty():
		return -MATE + ply if in_check(pos) else 0
	var best := -INF
	for m in _ordered(pos, moves):
		var sc := -search(apply(pos, m), depth - 1, -beta, -alpha, ply + 1)
		best = maxi(best, sc)
		alpha = maxi(alpha, sc)
		if alpha >= beta:
			break
	return best


## [[move, score], ...] for every legal move, scored for the side to move, best first.
static func root_scores(pos: Dictionary, depth: int) -> Array:
	var out: Array = []
	for m in legal_moves(pos):
		out.append([m, -search(apply(pos, m), depth - 1, -INF, INF, 1)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


## The opponent's strongest reply to a move already made (ties: first generated move).
static func best_reply(pos: Dictionary, depth: int) -> int:
	var moves := legal_moves(pos)
	var best := -1
	var best_score := -INF - 1
	for m in moves:
		var sc := -search(apply(pos, m), depth - 1, -INF, INF, 1)
		if sc > best_score:
			best_score = sc
			best = m
	return best
