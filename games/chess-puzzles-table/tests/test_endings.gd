extends SceneTree
## King and pawn endings. The table is checked against the game's own chess rules (every
## position in one part of the board, a spread of the rest), then all 40 endings: one first
## move keeps the result, any keeping move is accepted, they always come to an end, hints
## work from every position met, and undo, saving and "Show me" leave nothing behind.
const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
const E = preload("res://scripts/endings.gd")
const Session = preload("res://scripts/session.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 40:
			push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("endings watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	expect(E.ready(), "the table loads and has its full size")
	_table()
	_rook()
	_puzzles()
	_true_sentences()
	_random_play()
	print("test_endings: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _pos(wk: int, p: int, bk: int, turn: int) -> Dictionary:
	var b := PackedInt32Array()
	b.resize(64)
	b[wk] = R.KING
	b[p] = R.PAWN
	b[bk] = -R.KING
	return {"b": b, "turn": turn, "castle": 0, "ep": -1, "ks": PackedInt32Array([wk, bk]), "half": 0, "full": 1}


## Each entry must follow from the entries of its own moves: a win for the pawn's side needs
## one move to a shorter win, and against the lone king every move must lead to one.
func _table() -> void:
	var wins := 0
	var seen := 0
	for p in range(8, 56):
		for wk in 64:
			for bk in 64:
				if (wk * 7 + bk * 3 + p) % 23 != 0 or wk == bk or wk == p or bk == p:
					continue
				for turn in [R.WHITE, R.BLACK]:
					var pos := _pos(wk, p, bk, turn)
					if not R.is_sane(pos):
						continue
					seen += 1
					var v := E.plies(pos)
					wins += 1 if v > 0 else 0
					var low := 999
					var high := 0
					var all_win := true
					var moves := R.legal_moves(pos)
					for m in moves:
						var a := E.value_after(pos, m)
						if a > 0:
							low = mini(low, a)
							high = maxi(high, a)
						else:
							all_win = false
					var want := 0
					if turn == R.WHITE:
						want = 0 if low == 999 else (1 if low == 1 else low + 1)
					elif all_win and not moves.is_empty():
						want = high + 1
					expect(v == want, "%s: table says %d, its moves say %d" % [R.to_fen(pos), v, want])
					if v > 0 and seen % 50 == 0:
						expect(E.plies(R.mirror(pos)) == v, "%s: the same with Black's pawn" % R.to_fen(pos))
	expect(seen > 10000 and wins > 4000, "enough positions were checked (%d, %d wins)" % [seen, wins])
	print("table: %d positions checked, %d wins" % [seen, wins])


## Where a queen would be stalemate and a rook wins, the game takes the rook and says why.
func _rook() -> void:
	var s := Session.new()
	s.start({"id": "t", "kind": "promote", "group": 6, "fen": "8/k1P5/2K5/8/8/8/8/8 w - - 0 1", "key": "c7c8r", "reply": "", "finish": ""})
	expect(R.promo_of(s.move_for(R.parse_sq("c7"), R.parse_sq("c8"))) == R.ROOK, "a rook, because a queen is stalemate")
	expect(E.why(s.pos, R.parse_move("c7c8r")).contains("rook"), "and the hint says so")


func _puzzles() -> void:
	var n := 0
	for i in P.count():
		var p := P.get_puzzle(i)
		if not P.is_ending(p):
			continue
		n += 1
		var tag := str(p["id"])
		var pos := P.position(p)
		expect(R.is_sane(pos), "%s: legal position" % tag)
		expect((E.plies(pos) > 0) == (p["kind"] == "promote"), "%s: a win to find, or a draw to hold" % tag)
		expect((int(pos["turn"]) == E.pawn_side(pos)) == (p["kind"] == "promote"), "%s: the right side moves" % tag)
		var good: Array = []
		for m in R.legal_moves(pos):
			if E.keeps(pos, m):
				good.append(m)
		expect(good.size() == 1 and good[0] == P.key_move(p), "%s: exactly one first move keeps the result" % tag)
		var s := Session.new()
		s.start(p)
		var moves := 0
		while s.phase == "play" and moves < 40:
			moves += 1
			expect(s.why().length() > 20 and s.why().split(" ").size() <= 16, "%s: a short reason (%s)" % [tag, s.why()])
			if s.play(s.expected_move())["result"] == "correct":
				s.apply_reply()
		expect(s.phase == "solved" and s.done_steps() == P.steps(p), "%s: following the hints finishes it (%d moves)" % [tag, moves])
		expect(P.steps(p) >= 1 and P.steps(p) <= 8, "%s: at most eight diamonds" % tag)
		var saved := s.to_dict()
		var again := Session.new()
		expect(again.restore(JSON.parse_string(JSON.stringify(saved))) and again.phase == "solved" and R.to_fen(again.pos) == R.to_fen(s.pos), "%s: a saved ending resumes on the same board" % tag)
	expect(n == 40, "forty endings (%d)" % n)


## Plays each ending with random right moves and random mistakes. Mistakes are refused, shown,
## and taken back; what remains is still the same win or draw.
func _random_play() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227
	var shown := 0
	var longest := 0
	for i in P.count():
		var p := P.get_puzzle(i)
		if not P.is_ending(p):
			continue
		for round_no in 5:
			var s := Session.new()
			s.start(p)
			var guard := 0
			while s.phase == "play" and guard < 60:
				guard += 1
				var good: Array = []
				var bad: Array = []
				for m in s.legal_moves():
					if R.promo_of(m) in [0, R.QUEEN]:
						(good if E.keeps(s.pos, m) else bad).append(m)
				expect(not good.is_empty(), "%s: there is always a right move" % p["id"])
				if not bad.is_empty() and rng.randf() < 0.3:
					var fen := R.to_fen(s.pos)
					var before := s.to_dict()
					var slip: int = bad[rng.randi() % bad.size()]
					expect(s.play(slip)["result"] == "wrong" and s.note.split(" ").size() <= 10, "%s: a slip is named in ten words (%s)" % [p["id"], s.note])
					var held := R.to_fen(s.pos)
					var line := s.refutation()
					shown += 1
					longest = maxi(longest, (line["moves"] as PackedInt32Array).size())
					expect(line["text"] != "" and R.to_fen(s.pos) == held and s.phase == "wrong", "%s: showing it changes nothing" % p["id"])
					var pos := s.pos
					for m in line["moves"]:
						expect(R.is_legal(pos, m), "%s: the shown moves are legal" % p["id"])
						pos = R.apply(pos, m)
					expect(s.undo() and R.to_fen(s.pos) == fen and s.to_dict() == before, "%s: and it is taken back whole" % p["id"])
				# mostly sensible, sometimes any right move
				var pick: int = s.expected_move() if rng.randf() < 0.7 else good[rng.randi() % good.size()]
				if s.play(pick)["result"] == "correct":
					s.apply_reply()
			expect(s.phase == "solved", "%s: it comes to an end (%d moves)" % [p["id"], guard])
	print("random play: %d slips shown, longest line %d moves" % [shown, longest])


## Every sentence must be TRUE of the board it is said about: each move of a spread of positions,
## right or wrong, with the pawn on either side.
func _true_sentences() -> void:
	var said := {}
	for p in range(8, 56):
		for wk in 64:
			for bk in 64:
				if (wk * 5 + bk * 11 + p * 3) % 61 != 0 or wk == bk or wk == p or bk == p:
					continue
				for turn in [R.WHITE, R.BLACK]:
					var pos := _pos(wk, p, bk, turn)
					if not R.is_sane(pos):
						continue
					if (wk + bk) % 2 == 1:
						pos = R.mirror(pos)
					for m in R.legal_moves(pos):
						if not R.promo_of(m) in [0, R.QUEEN]:
							continue
						var good := E.keeps(pos, m)
						var text := E.why(pos, m) if good else E.slip(pos, m)
						said[text] = int(said.get(text, 0)) + 1
						expect(_is_true(text, pos, m), "%s %s: \"%s\" is true" % [R.to_fen(pos), R.move_str(m), text])
						if not good and said[text] % 7 == 0:
							_check_shown(pos, m)
	expect(said.size() >= 18, "the test met most sentences (%d)" % said.size())
	print("sentences: %d different ones checked" % said.size())


func _is_true(text: String, pos: Dictionary, m: int) -> bool:
	var after := R.apply(pos, m)
	var moves := R.legal_moves(after)
	var p := E.pawn_sq(after)
	var side := E.pawn_side(pos)
	var takes := false
	var pawn_moves := false
	for k in moves:
		takes = takes or R.is_capture(after, k)
		pawn_moves = pawn_moves or R.from_of(k) == p
	var up := p + (8 if side == R.WHITE else -8)
	match text:
		"Now the other king takes your pawn.":
			return takes and R.promo_of(m) == 0
		"Now the other king takes your new queen.":
			return takes and R.promo_of(m) == R.QUEEN
		"No move left for the other side: a draw.", "Now the other side has no move at all: stalemate, a draw.":
			return R.is_stalemate(after)
		"Kings face to face, and the other one must give way.":
			return E.facing(after) and not pawn_moves
		"Push now: the other king has to step aside.":
			return R.in_check(after) or (after["ks"] as PackedInt32Array)[1 if side == R.WHITE else 0] == up
		"The other king cannot catch the pawn now.", "The pawn runs, and your king is too far.":
			return _runs_home(after)
		"Your king stands right in front of the pawn, so it cannot move.":
			return R.to_of(m) == up
		"Your king reaches the pawn in time.":
			return E._dist(R.to_of(m), p) == 1
		"Take the pawn: without it nobody can win.":
			return p < 0
		"The pawn is home and the new queen is safe.":
			return not takes and not moves.is_empty() or R.is_checkmate(after)
		"Now the other king stands face to face. A draw.":
			return E.plies(after) == 0 and E.facing(R.apply(after, E.defend(after)))
		"Now your king must give way to the pawn.":
			return E.facing(R.apply(after, E.winning_move(after)))
		"The king goes first and clears the road for the pawn.", "Your king steps up to help the pawn.", "This square keeps the win.", "Push now: the pawn moves closer to home.":
			return E.plies(after) > 0
		"Too soon for the pawn. It is a draw now.", "The win is gone. It is a draw now.", "From here your king can still stop the pawn.":
			return E.plies(after) == 0
		"That lets the pawn through.":
			return E.plies(after) > 0
	return false


## The pawn goes straight home whatever the lone king does; its own king stays where it is.
func _runs_home(pos: Dictionary) -> bool:
	for i in 14:
		if int(pos["turn"]) == E.pawn_side(pos):
			var p := E.pawn_sq(pos)
			var to := p + (8 if E.pawn_side(pos) == R.WHITE else -8)
			var last := to >> 3 in [0, 7]
			var push := R.mv(p, to, R.QUEEN if last else 0)
			if not R.is_legal(pos, push):
				return false
			if last:
				return true
			pos = R.apply(pos, push)
		else:
			pos = R.apply(pos, E.defend(pos))
			if E.pawn_sq(pos) < 0:
				return false
	return false


## The replay ends the way its last line says.
func _check_shown(pos: Dictionary, m: int) -> void:
	var line := E.refute(R.apply(pos, m))
	var at := R.apply(pos, m)
	var taken := 0
	var home := false
	for k in line["moves"]:
		expect(R.is_legal(at, k), "%s %s: shown moves are legal" % [R.to_fen(pos), R.move_str(m)])
		if R.is_capture(at, k):
			taken = absi((at["b"] as PackedInt32Array)[R.to_of(k)])
		home = R.promo_of(k) > 0
		at = R.apply(at, k)
	var ok := false
	match line["text"]:
		"The pawn is gone: a draw.":
			ok = taken == R.PAWN
		"The new queen is gone: a draw.":
			ok = taken == R.QUEEN
		"The pawn gets home.":
			ok = home
		"No move left: a draw.":
			ok = R.is_stalemate(at)
		"The pawn cannot be stopped.":
			ok = E.plies(at) > 0
		"The king holds the road: a draw.":
			ok = E.plies(at) == 0 and E.pawn_sq(at) >= 0
	expect(ok, "%s %s: the replay really ends with \"%s\"" % [R.to_fen(pos), R.move_str(m), line["text"]])
