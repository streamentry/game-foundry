extends SceneTree
## Pure logic: the move generator (perft on the start position and four well-known test
## positions, castling, en passant, promotion, mate and stalemate), the solvers, and a proof
## of every puzzle: legal position, a unique first move, the stored reply and finish checked.
const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
const Session = preload("res://scripts/session.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(280.0)
	watchdog.timeout.connect(func() -> void:
		push_error("rules watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	_fen()
	_perft()
	_special()
	_mirror()
	_solvers()
	_puzzles()
	_sessions()
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _p(fen: String) -> Dictionary:
	return R.from_fen(fen)


func _fen() -> void:
	for fen in [R.START_FEN, "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
			"4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", "8/P6k/8/8/8/8/8/K7 b - - 3 40"]:
		expect(R.to_fen(_p(fen)) == fen, "FEN round trip: %s" % fen)
	expect(_p("not a fen").is_empty(), "a bad FEN is rejected")
	expect(not R.is_sane(_p("8/8/8/8/8/8/8/8 w - - 0 1")), "a board with no kings is not sane")
	expect(R.parse_move("e2e4") == R.mv(12, 28) and R.move_str(R.mv(12, 28)) == "e2e4", "move strings round trip")
	expect(R.move_str(R.parse_move("c7c8q")) == "c7c8q", "promotion strings round trip")
	expect(R.sq_name(0) == "a1" and R.sq_name(63) == "h8" and R.parse_sq("e4") == 28, "square names")


func _perft() -> void:
	var cases := [
		[R.START_FEN, [20, 400, 8902]],
		["r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", [48, 2039, 97862]],
		["8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", [14, 191, 2812, 43238]],
		["r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", [6, 264, 9467]],
		["rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", [44, 1486, 62379]],
	]
	for c in cases:
		var pos := _p(c[0])
		for d in (c[1] as Array).size():
			var got := R.perft(pos, d + 1)
			expect(got == c[1][d], "perft depth %d of %s = %d (got %d)" % [d + 1, str(c[0]).left(18), c[1][d], got])


func _special() -> void:
	var mate := _p("rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3")
	expect(R.is_checkmate(mate) and R.in_check(mate), "fool's mate is checkmate")
	var stale := _p("k7/2Q5/1K6/8/8/8/8/8 b - - 0 1")
	expect(R.is_stalemate(stale) and not R.is_checkmate(stale), "a stalemate is not a mate")
	var castle := _p("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
	expect(R.is_legal(castle, R.parse_move("e1g1")) and R.is_legal(castle, R.parse_move("e1c1")), "both castles are legal")
	var c2 := R.apply(castle, R.parse_move("e1g1"))
	expect((c2["b"] as PackedInt32Array)[5] == R.ROOK and (c2["b"] as PackedInt32Array)[6] == R.KING and (c2["castle"] & 3) == 0, "castling moves the rook and drops the rights")
	var attacked := _p("r3k2r/8/8/8/8/8/5r2/R3K2R w KQkq - 0 1")
	expect(not R.is_legal(attacked, R.parse_move("e1g1")) and R.is_legal(attacked, R.parse_move("e1c1")), "no castling through an attacked square")
	var ep := _p("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1")
	expect(R.is_legal(ep, R.parse_move("e5d6")), "en passant is legal")
	expect((R.apply(ep, R.parse_move("e5d6"))["b"] as PackedInt32Array)[35] == 0, "en passant removes the pawn")
	var promo := _p("8/P6k/8/8/8/8/8/K7 w - - 0 1")
	var n := 0
	for m in R.legal_moves(promo):
		if R.promo_of(m) != 0:
			n += 1
	expect(n == 4, "a pawn on the seventh has four promotions (%d)" % n)
	var pin := _p("4k3/4r3/8/8/8/8/4N3/4K3 w - - 0 1")
	for m in R.legal_moves(pin):
		expect(R.from_of(m) != 12, "a pinned knight cannot move")
	expect(R.is_sane(_p(R.START_FEN)) and not R.is_sane(_p("4k2Q/8/8/8/8/8/8/4K3 w - - 0 1")), "is_sane rejects a side in check that did not move")


func _mirror() -> void:
	for p in [R.START_FEN, "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1"]:
		var pos := _p(p)
		var mir := R.mirror(pos)
		expect(R.to_fen(R.mirror(mir)) == R.to_fen(pos), "mirror twice is the identity")
		expect(R.perft(mir, 2) == R.perft(pos, 2), "a mirrored position has the same move count")
	expect(R.mirror_move(R.parse_move("d6d8")) == R.parse_move("d3d1"), "moves mirror with the board")


func _solvers() -> void:
	var back := _p("6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1")
	var mates := R.mating_moves(back, 1)
	expect(mates.size() == 1 and mates[0] == R.parse_move("a1a8"), "back-rank mate in one is found")
	expect(not R.forces_mate(_p(R.START_FEN), 2), "no forced mate in two from the start position")
	expect(R.forces_mate(_p("k7/8/1K6/8/8/8/8/7R w - - 0 1"), 1), "king and rook mate on the edge")
	expect(R.search(_p("4k3/8/8/8/8/8/4q3/4KQ2 w - - 0 1"), 1) >= 0, "search runs")
	var hang := _p("4k3/8/8/3q4/8/8/8/3RK3 w - - 0 1")
	var sc := R.root_scores(hang, 2)
	expect(sc[0][0] == R.parse_move("d1d5"), "the search takes a hanging queen")


func _puzzles() -> void:
	expect(P.count() == 100, "there are 100 puzzles (%d)" % P.count())
	var ids := {}
	var per_group := {}
	var black_to_move := 0
	var seen_fens := {}
	for i in P.count():
		var p := P.get_puzzle(i)
		var tag := str(p["id"])
		expect(not ids.has(tag), "%s: id is unique" % tag)
		ids[tag] = true
		per_group[p["group"]] = int(per_group.get(p["group"], 0)) + 1
		expect(P.GROUPS[p["group"]]["kind"] == p["kind"], "%s: group kind matches" % tag)
		var pos := P.position(p)
		expect(not pos.is_empty() and R.is_sane(pos), "%s: legal position, kings safe" % tag)
		expect(not seen_fens.has(p["fen"]), "%s: position is not a duplicate" % tag)
		seen_fens[p["fen"]] = true
		if pos["turn"] == R.BLACK:
			black_to_move += 1
		var key := P.key_move(p)
		expect(R.is_legal(pos, key), "%s: key move is legal" % tag)
		expect(R.promo_of(key) == 0 or R.promo_of(key) == R.QUEEN, "%s: a promoting key promotes to a queen" % tag)
		match p["kind"]:
			"mate1":
				var m1 := R.mating_moves(pos, 1)
				expect(m1.size() == 1 and m1[0] == key, "%s: the key is the only mate in one (%d mates)" % [tag, m1.size()])
			"mate2":
				expect(R.mating_moves(pos, 1).is_empty(), "%s: there is no mate in one" % tag)
				var m2 := R.mating_moves(pos, 2)
				expect(m2.size() == 1 and m2[0] == key, "%s: the key is the only mate in two (%d)" % [tag, m2.size()])
				var after := R.apply(pos, key)
				var reply := P.reply_move(p)
				expect(R.is_legal(after, reply), "%s: the stored reply is legal" % tag)
				expect(R.forces_mate(R.apply(after, reply), 1), "%s: mate follows the stored reply" % tag)
				expect(R.legal_moves(after).size() >= 2, "%s: Black has a real choice of replies" % tag)
			"fork":
				_check_fork(p, pos, key)
	for g in P.GROUPS.size():
		expect(per_group.get(g, 0) == 10, "group %d has ten puzzles" % g)
	expect(black_to_move >= 15 and black_to_move <= 45, "both colours are played (%d black)" % black_to_move)


func _check_fork(p: Dictionary, pos: Dictionary, key: int) -> void:
	var tag := str(p["id"])
	var base := R.material(pos["b"]) * int(pos["turn"])
	var scores := R.root_scores(pos, 3)
	expect(scores[0][0] == key, "%s: the key is the best first move" % tag)
	expect(int(scores[0][1]) - int(scores[1][1]) >= 2, "%s: it beats every other move by 2 or more (%d vs %d)" % [tag, scores[0][1], scores[1][1]])
	expect(int(scores[0][1]) >= base + 3, "%s: it wins at least 3 points of material (+%d)" % [tag, int(scores[0][1]) - base])
	expect(not R.is_capture(pos, key), "%s: the fork itself is a quiet move" % tag)
	var after := R.apply(pos, key)
	var reply := P.reply_move(p)
	expect(R.is_legal(after, reply), "%s: the stored reply is legal" % tag)
	var best_for_black := R.best_reply(after, 2)
	var s_reply := -R.search(R.apply(after, reply), 1, -R.INF, R.INF, 1)
	var s_best := -R.search(R.apply(after, best_for_black), 1, -R.INF, R.INF, 1)
	expect(s_reply == s_best, "%s: the stored reply is a best defence" % tag)
	var after2 := R.apply(after, reply)
	var fin := P.finish_move(p)
	expect(R.is_legal(after2, fin), "%s: the finishing move is legal" % tag)
	var fs := R.root_scores(after2, 2)
	expect(int(fs[0][1]) >= base + 2, "%s: the finish keeps at least 2 points (+%d)" % [tag, int(fs[0][1]) - base])
	var fin_ok := false
	for s in fs:
		if s[0] == fin:
			fin_ok = int(s[1]) == int(fs[0][1])
	expect(fin_ok, "%s: the finishing move is among the best" % tag)


func _sessions() -> void:
	for i in P.count():
		var p := P.get_puzzle(i)
		var tag := str(p["id"])
		var s := Session.new()
		s.start(p)
		var start_fen := R.to_fen(s.pos)
		expect(s.why().length() > 20, "%s: there is a hint sentence" % tag)
		expect(not s.can_undo(), "%s: nothing to undo at the start" % tag)
		# a wrong move is refused with a sentence and can be undone
		var wrong := -1
		for m in s.legal_moves():
			if m != P.key_move(p):
				wrong = m
				break
		var r := s.play(wrong)
		expect(r["result"] == "wrong" and s.phase == "wrong" and s.note != "", "%s: a wrong move says so (%s)" % [tag, s.note])
		expect(s.play(P.key_move(p))["result"] == "illegal", "%s: nothing plays while wrong" % tag)
		expect(s.can_undo() and s.undo() and R.to_fen(s.pos) == start_fen and s.phase == "play", "%s: undo takes the wrong try back" % tag)
		# hints
		var key := P.key_move(p)
		expect(s.hint() == 1 and s.hint_from() == R.from_of(key) and s.hint_to() == -1, "%s: first hint shows the piece" % tag)
		expect(s.hint() == 2 and s.hint_to() == R.to_of(key), "%s: second hint shows the square" % tag)
		# the answer
		var guard := 0
		var saved := {}
		while s.phase == "play" and guard < 40:
			guard += 1
			var res := s.play(s.expected_move())
			if res["result"] == "correct":
				s.apply_reply()
				saved = s.to_dict()
		expect(s.phase == "solved" and s.done_steps() == P.steps(p), "%s: playing the answer solves it" % tag)
		if not saved.is_empty():
			var again := Session.new()
			expect(again.restore(saved) and R.to_fen(again.pos) != start_fen and again.phase == "play", "%s: a saved session resumes" % tag)
		expect(s.undo() and s.phase == "play" and (P.is_ending(p) or s.step == P.steps(p) - 1), "%s: undo after solving goes back one move" % tag)
		while s.undo():
			pass
		expect(R.to_fen(s.pos) == start_fen and s.step == 0, "%s: undo returns to the start" % tag)
	var bad := Session.new()
	expect(not bad.restore(null) and not bad.restore({"id": "zz", "moves": []}) and not bad.restore({"id": "m1-01", "moves": [5]}), "bad saves are refused")
	expect(not bad.restore({"id": "m1-01", "moves": "x"}), "a malformed move list is refused")
