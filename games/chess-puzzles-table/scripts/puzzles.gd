extends RefCounted
## The 60 puzzles. Every position was composed for this game (built by a position search,
## see dev/gen.gd, then proved by tests/test_rules.gd with the solver in rules.gd): no
## position is taken from a book or database.
##
## kind  mate1: one move that checkmates (the only mating move).
##       mate2: one move after which Black (or White) cannot stop mate next move (the only
##              such move); `reply` is the defence the computer plays.
##       fork:  one move that wins material by force within three plies (the only one that
##              does); `reply` is the computer's best defence, `finish` the move that cashes in.
## Moves are "from to [promotion]" in coordinate form, e.g. "d6d8".

const R = preload("res://scripts/rules.gd")

const GROUPS := [
	{"name": "Mate in one: queen and rook", "kind": "mate1"},
	{"name": "Mate in one: bishop, knight, pawn", "kind": "mate1"},
	{"name": "Mate in two: start with check", "kind": "mate2"},
	{"name": "Mate in two: a quiet first move", "kind": "mate2"},
	{"name": "Forks: the knight", "kind": "fork"},
	{"name": "Forks: bishop, rook, queen, pawn", "kind": "fork"},
]
const GOALS := {"mate1": "Mate in one", "mate2": "Mate in two", "fork": "Win material"}
const STEPS := {"mate1": 1, "mate2": 2, "fork": 2}

const LIST := [
	{"id": "m1-01", "kind": "mate1", "group": 0, "fen": "7k/5ppp/3R4/8/2B1K3/8/8/8 w - - 0 1", "key": "d6d8", "reply": "", "finish": ""},
	{"id": "m1-02", "kind": "mate1", "group": 0, "fen": "4n2k/5Bpp/8/2Q4n/8/8/8/6K1 w - - 0 1", "key": "c5f8", "reply": "", "finish": ""},
	{"id": "m1-03", "kind": "mate1", "group": 0, "fen": "8/8/1k6/5r2/4q3/3P4/1PP5/2K1B3 b - - 0 1", "key": "e4e1", "reply": "", "finish": ""},
	{"id": "m1-04", "kind": "mate1", "group": 0, "fen": "1k6/1pp5/1p1p2R1/1K6/8/R7/8/8 w - - 0 1", "key": "g6g8", "reply": "", "finish": ""},
	{"id": "m1-05", "kind": "mate1", "group": 0, "fen": "6k1/4pppp/8/8/K5P1/8/8/7Q w - - 0 1", "key": "h1a8", "reply": "", "finish": ""},
	{"id": "m1-06", "kind": "mate1", "group": 0, "fen": "3r4/3k4/2p5/1r6/8/KP6/PP6/8 b - - 0 1", "key": "d8a8", "reply": "", "finish": ""},
	{"id": "m1-07", "kind": "mate1", "group": 0, "fen": "4k3/3ppp2/8/1R1PR3/8/8/8/2K5 w - - 0 1", "key": "b5b8", "reply": "", "finish": ""},
	{"id": "m1-08", "kind": "mate1", "group": 0, "fen": "1k6/pp6/2pp1Q2/8/8/2P5/8/7K w - - 0 1", "key": "f6d8", "reply": "", "finish": ""},
	{"id": "m1-09", "kind": "mate1", "group": 0, "fen": "8/8/4p3/r6b/4k3/8/3PPPP1/5K2 b - - 0 1", "key": "a5a1", "reply": "", "finish": ""},
	{"id": "m1-10", "kind": "mate1", "group": 0, "fen": "k2r4/pp6/p4Q2/8/1K5N/8/8/5R2 w - - 0 1", "key": "f6d8", "reply": "", "finish": ""},
	{"id": "m1-11", "kind": "mate1", "group": 1, "fen": "7k/5P1p/5p2/8/1KQ5/8/2B5/8 w - - 0 1", "key": "f7f8q", "reply": "", "finish": ""},
	{"id": "m1-12", "kind": "mate1", "group": 1, "fen": "8/2n5/kb6/1p6/N7/8/Q7/K7 w - - 0 1", "key": "a4c5", "reply": "", "finish": ""},
	{"id": "m1-13", "kind": "mate1", "group": 1, "fen": "8/6r1/8/4b3/2k4P/5P1K/6nP/8 b - - 0 1", "key": "g2f4", "reply": "", "finish": ""},
	{"id": "m1-14", "kind": "mate1", "group": 1, "fen": "8/7N/6pn/5p1k/6R1/3N4/6K1/8 w - - 0 1", "key": "h7f6", "reply": "", "finish": ""},
	{"id": "m1-15", "kind": "mate1", "group": 1, "fen": "4k1b1/2P1pp2/8/2B5/8/1R6/8/2K5 w - - 0 1", "key": "c7c8q", "reply": "", "finish": ""},
	{"id": "m1-16", "kind": "mate1", "group": 1, "fen": "4k3/8/8/7b/8/1P4q1/P1p5/K2N4 b - - 0 1", "key": "c2c1q", "reply": "", "finish": ""},
	{"id": "m1-17", "kind": "mate1", "group": 1, "fen": "3N3k/7p/5p1p/8/1N6/6R1/8/K7 w - - 0 1", "key": "d8f7", "reply": "", "finish": ""},
	{"id": "m1-18", "kind": "mate1", "group": 1, "fen": "6bk/5p1p/7p/6B1/4B3/8/5K2/8 w - - 0 1", "key": "g5f6", "reply": "", "finish": ""},
	{"id": "m1-19", "kind": "mate1", "group": 1, "fen": "8/8/8/3k4/8/P2P4/P1P5/1Kb4r b - - 0 1", "key": "c1a3", "reply": "", "finish": ""},
	{"id": "m1-20", "kind": "mate1", "group": 1, "fen": "3k4/B2Pp3/2pp1p2/6b1/6Q1/7K/8/8 w - - 0 1", "key": "a7b6", "reply": "", "finish": ""},
	{"id": "m2-01", "kind": "mate2", "group": 2, "fen": "6k1/5p2/8/N5K1/8/6Q1/8/8 w - - 0 1", "key": "g5f6", "reply": "g8h8", "finish": ""},
	{"id": "m2-02", "kind": "mate2", "group": 2, "fen": "7k/7p/4Q1r1/8/8/4B3/8/3K4 w - - 0 1", "key": "e3d4", "reply": "g6f6", "finish": ""},
	{"id": "m2-03", "kind": "mate2", "group": 2, "fen": "8/7k/8/8/n2b4/3P4/5r2/1K6 b - - 0 1", "key": "a4c3", "reply": "b1c1", "finish": ""},
	{"id": "m2-04", "kind": "mate2", "group": 2, "fen": "k7/8/pQ1r4/8/K7/8/8/1B6 w - - 0 1", "key": "b1e4", "reply": "d6c6", "finish": ""},
	{"id": "m2-05", "kind": "mate2", "group": 2, "fen": "5k2/5p2/8/3n4/5QR1/8/5K2/8 w - - 0 1", "key": "f4d6", "reply": "d5e7", "finish": ""},
	{"id": "m2-06", "kind": "mate2", "group": 2, "fen": "8/5k2/8/8/1q6/2r5/5P2/1R1KB3 b - - 0 1", "key": "b4b1", "reply": "d1e2", "finish": ""},
	{"id": "m2-07", "kind": "mate2", "group": 2, "fen": "8/1Q3p1k/5p2/5p1N/8/5K2/8/6R1 w - - 0 1", "key": "b7f7", "reply": "h7h6", "finish": ""},
	{"id": "m2-08", "kind": "mate2", "group": 2, "fen": "k1b1R3/1p1n4/1pp5/8/5RK1/8/8/8 w - - 0 1", "key": "e8c8", "reply": "d7b8", "finish": ""},
	{"id": "m2-09", "kind": "mate2", "group": 2, "fen": "8/r1b5/8/8/7k/1P1B4/P3p3/K2N4 b - - 0 1", "key": "e2d1q", "reply": "a1b2", "finish": ""},
	{"id": "m2-10", "kind": "mate2", "group": 2, "fen": "6k1/4pp1p/4p3/8/2Q4K/8/7R/4N3 w - - 0 1", "key": "h2g2", "reply": "g8h8", "finish": ""},
	{"id": "m2-11", "kind": "mate2", "group": 3, "fen": "k7/p1p5/5R2/4K3/8/2R5/8/8 w - - 0 1", "key": "c3b3", "reply": "a7a6", "finish": ""},
	{"id": "m2-12", "kind": "mate2", "group": 3, "fen": "5k2/6p1/4p3/6K1/7B/8/8/3RN3 w - - 0 1", "key": "g5g6", "reply": "e6e5", "finish": ""},
	{"id": "m2-13", "kind": "mate2", "group": 3, "fen": "6b1/8/5q2/8/3k4/6PP/7P/6K1 b - - 0 1", "key": "g8c4", "reply": "g3g4", "finish": ""},
	{"id": "m2-14", "kind": "mate2", "group": 3, "fen": "5B2/1b6/p7/k5P1/7K/8/7Q/8 w - - 0 1", "key": "h2b2", "reply": "a5a4", "finish": ""},
	{"id": "m2-15", "kind": "mate2", "group": 3, "fen": "R1b2k2/8/6pp/8/8/8/5K2/Q7 w - - 0 1", "key": "a1a7", "reply": "g6g5", "finish": ""},
	{"id": "m2-16", "kind": "mate2", "group": 3, "fen": "8/8/8/6k1/1p6/N3q3/P1P5/K7 b - - 0 1", "key": "b4a3", "reply": "a1b1", "finish": ""},
	{"id": "m2-17", "kind": "mate2", "group": 3, "fen": "6k1/6p1/5p1p/4P2K/R7/B7/8/8 w - - 0 1", "key": "h5g6", "reply": "f6f5", "finish": ""},
	{"id": "m2-18", "kind": "mate2", "group": 3, "fen": "4R3/kBp5/pp6/1p6/5K2/8/8/8 w - - 0 1", "key": "b7c6", "reply": "b5b4", "finish": ""},
	{"id": "m2-19", "kind": "mate2", "group": 3, "fen": "8/8/8/2q3k1/8/pP6/PPP5/K2N4 b - - 0 1", "key": "c5c2", "reply": "b2a3", "finish": ""},
	{"id": "m2-20", "kind": "mate2", "group": 3, "fen": "3k4/1p1p4/3p1p2/3KB3/2Q5/7P/8/8 w - - 0 1", "key": "d5d6", "reply": "f6f5", "finish": ""},
	{"id": "fk-01", "kind": "fork", "group": 4, "fen": "8/5r2/8/7K/4pPN1/3k4/8/8 w - - 0 1", "key": "g4e5", "reply": "d3e3", "finish": "e5f7"},
	{"id": "fk-02", "kind": "fork", "group": 4, "fen": "8/4PK2/5p2/P7/8/2k5/1N3q2/8 w - - 0 1", "key": "b2d1", "reply": "c3b3", "finish": "d1f2"},
	{"id": "fk-03", "kind": "fork", "group": 4, "fen": "8/5p2/8/1p3Pk1/8/3B4/K3n3/8 b - - 0 1", "key": "e2c1", "reply": "a2b2", "finish": "c1d3"},
	{"id": "fk-04", "kind": "fork", "group": 4, "fen": "2N5/8/2q2P2/1k6/7K/3p4/1P6/8 w - - 0 1", "key": "c8a7", "reply": "b5c5", "finish": "b2b4"},
	{"id": "fk-05", "kind": "fork", "group": 4, "fen": "8/5K2/5p2/1N6/2r5/7P/2r5/1k6 w - - 0 1", "key": "b5a3", "reply": "b1c1", "finish": "a3c4"},
	{"id": "fk-06", "kind": "fork", "group": 4, "fen": "8/3p4/3R2p1/K1n5/4k3/8/5p2/5B2 b - - 0 1", "key": "c5b7", "reply": "a5b5", "finish": "b7d6"},
	{"id": "fk-07", "kind": "fork", "group": 4, "fen": "8/8/2N1P3/3p4/p6p/4K3/q1k5/8 w - - 0 1", "key": "c6b4", "reply": "c2b2", "finish": "b4a2"},
	{"id": "fk-08", "kind": "fork", "group": 4, "fen": "7K/2B3p1/3p4/3r1N2/P1k5/8/8/8 w - - 0 1", "key": "f5e3", "reply": "c4d4", "finish": "e3d5"},
	{"id": "fk-09", "kind": "fork", "group": 4, "fen": "7B/3B4/8/8/1K1P2p1/2n2k2/2p5/2R5 b - - 0 1", "key": "c3a2", "reply": "b4b3", "finish": "a2c1"},
	{"id": "fk-10", "kind": "fork", "group": 4, "fen": "6k1/1n3q2/P7/2p2N2/7K/3p4/1B1p4/8 w - - 0 1", "key": "f5h6", "reply": "g8f8", "finish": "h6f7"},
	{"id": "fk-11", "kind": "fork", "group": 5, "fen": "1q6/8/3k4/8/2K3P1/5P2/Q7/8 w - - 0 1", "key": "a2h2", "reply": "d6e6", "finish": "h2b8"},
	{"id": "fk-12", "kind": "fork", "group": 5, "fen": "8/8/1rp5/2k5/p6R/8/3B3K/8 w - - 0 1", "key": "d2e3", "reply": "c5b5", "finish": "e3b6"},
	{"id": "fk-13", "kind": "fork", "group": 5, "fen": "8/8/4Np2/k5r1/8/P5p1/8/5Q1K b - - 0 1", "key": "g3g2", "reply": "f1g2", "finish": "g5g2"},
	{"id": "fk-14", "kind": "fork", "group": 5, "fen": "8/6k1/8/K2PP2Q/8/7p/6p1/2r5 w - - 0 1", "key": "h5g5", "reply": "g7h7", "finish": "g5c1"},
	{"id": "fk-15", "kind": "fork", "group": 5, "fen": "8/1r1P4/4p3/b7/8/5k1B/8/5KR1 w - - 0 1", "key": "h3g2", "reply": "f3g3", "finish": "g2e4"},
	{"id": "fk-16", "kind": "fork", "group": 5, "fen": "8/2k5/Q7/P4P2/p1K5/8/8/3b1N2 b - - 0 1", "key": "d1e2", "reply": "c4d4", "finish": "e2a6"},
	{"id": "fk-17", "kind": "fork", "group": 5, "fen": "8/1pP1K1p1/8/8/k1q5/3R4/1P6/8 w - - 0 1", "key": "b2b3", "reply": "c4b3", "finish": "d3b3"},
	{"id": "fk-18", "kind": "fork", "group": 5, "fen": "3n4/8/5p2/8/2P5/1R6/K6p/5k1q w - - 0 1", "key": "b3b1", "reply": "f1g2", "finish": "b1h1"},
	{"id": "fk-19", "kind": "fork", "group": 5, "fen": "1N5R/3P4/2P5/1k5K/8/8/4r3/2b5 b - - 0 1", "key": "e2h2", "reply": "h5g4", "finish": "h2h8"},
	{"id": "fk-20", "kind": "fork", "group": 5, "fen": "3R4/p7/b7/8/2p5/k6p/6P1/1R3RK1 w - - 0 1", "key": "b1a1", "reply": "a3b3", "finish": "d8b8"},
]


static func count() -> int:
	return LIST.size()


static func get_puzzle(i: int) -> Dictionary:
	return LIST[clampi(i, 0, LIST.size() - 1)]


static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i]["id"] == id:
			return i
	return -1


static func group_indices(group: int) -> Array:
	var out: Array = []
	for i in LIST.size():
		if int(LIST[i]["group"]) == group:
			out.append(i)
	return out


static func position(p: Dictionary) -> Dictionary:
	return R.from_fen(p["fen"])


static func key_move(p: Dictionary) -> int:
	return R.parse_move(p["key"])


static func reply_move(p: Dictionary) -> int:
	return R.parse_move(p["reply"]) if p["reply"] != "" else -1


static func finish_move(p: Dictionary) -> int:
	return R.parse_move(p["finish"]) if p["finish"] != "" else -1


static func steps(p: Dictionary) -> int:
	return int(STEPS[p["kind"]])


static func goal(p: Dictionary) -> String:
	return GOALS[p["kind"]]


static func side_name(turn: int) -> String:
	return "White" if turn == R.WHITE else "Black"


## One plain sentence that explains the key move without naming its square.
static func why(p: Dictionary) -> String:
	var pos := position(p)
	var key := key_move(p)
	var b: PackedInt32Array = pos["b"]
	var piece: String = R.NAMES[absi(b[R.from_of(key)])]
	var after := R.apply(pos, key)
	var gives_check := R.in_check(after)
	match p["kind"]:
		"mate1":
			return "The %s gives check, and the king has no safe square left." % piece
		"mate2":
			if gives_check:
				return "Start with a check by the %s: every reply allows mate next move." % piece
			return "A quiet %s move: whatever %s replies, mate follows." % [piece, side_name(after["turn"])]
		_:
			var targets: Array = []
			for t in R.attacks_from(after["b"], R.to_of(key)):
				var q: int = (after["b"] as PackedInt32Array)[t]
				if q * int(pos["turn"]) < 0:
					targets.append(absi(q))
			targets.sort_custom(func(x: int, y: int) -> bool: return (100 if x == R.KING else R.VALUE[x]) > (100 if y == R.KING else R.VALUE[y]))
			if targets.size() >= 2:
				return "The %s attacks the %s and the %s at once." % [piece, R.NAMES[targets[0]], R.NAMES[targets[1]]]
			return "The %s attacks two things at once and wins material." % piece
