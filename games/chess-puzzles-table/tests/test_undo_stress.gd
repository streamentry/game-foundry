extends SceneTree
## Undo stress: 1,000 seeded rounds of random play on random puzzles. Every round must undo
## back to the exact position captured right after start(). Also: undo after a wrong try
## restores play, and Session.restore(to_dict()) round-trips mid-puzzle and with a wrong
## try pending (also through JSON, the way a save file would carry it).
const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
const Session = preload("res://scripts/session.gd")
const ROUNDS := 1000
const SEED := 12345
var checks := 0
var failures := 0
var undos := 0
var wrongs := 0
var solves := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("undo stress watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	_random_rounds()
	_restore_round_trips()
	print("test_undo_stress: %d checks, %d failures (undos %d, wrong tries %d, solves %d)"
		% [checks, failures, undos, wrongs, solves])
	quit(1 if failures > 0 else 0)


func _random_rounds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for round in ROUNDS:
		var idx := rng.randi_range(0, P.count() - 1)
		var p: Dictionary = P.get_puzzle(idx)
		var tag := "round %d (%s)" % [round, p["id"]]
		var s := Session.new()
		s.start(p)
		var start_fen := R.to_fen(s.pos)
		var start_b: PackedInt32Array = (s.pos["b"] as PackedInt32Array).duplicate()
		var start_turn: int = s.turn()
		var moves := rng.randi_range(1, 4)
		for k in moves:
			if s.phase != "play":
				break
			var legal: PackedInt32Array = s.legal_moves()
			if legal.is_empty():
				break
			var before_fen := R.to_fen(s.pos)
			var m: int = legal[rng.randi_range(0, legal.size() - 1)]
			var res: Dictionary = s.play(m)
			match res["result"]:
				"correct":
					expect(s.phase == "reply", "%s: a correct move waits for the reply" % tag)
					expect(not s.can_undo(), "%s: no undo while the reply is pending" % tag)
					s.apply_reply()
				"solved":
					solves += 1
				"wrong":
					wrongs += 1
					expect(s.phase == "wrong" and s.can_undo(), "%s: a wrong try can be undone" % tag)
					expect(s.undo(), "%s: undo takes back the wrong try" % tag)
					expect(s.phase == "play" and R.to_fen(s.pos) == before_fen and s.wrong_move == -1,
						"%s: undo after a wrong move restores play" % tag)
				_:
					expect(false, "%s: a legal move was refused (%s)" % [tag, res["result"]])
		# Undo everything: the stack must empty exactly at the starting position.
		while s.can_undo():
			expect(s.undo(), "%s: undo returns true while can_undo" % tag)
			undos += 1
		expect(not s.can_undo(), "%s: nothing left to undo" % tag)
		expect(R.to_fen(s.pos) == start_fen, "%s: undo restores the starting FEN" % tag)
		expect((s.pos["b"] as PackedInt32Array) == start_b and s.turn() == start_turn,
			"%s: undo restores the board and side to move" % tag)
		expect(s.step == 0 and s.phase == "play" and s.hint_level == 0 and s.played.is_empty(),
			"%s: undo restores step 0, play phase, no hints" % tag)


func _restore_round_trips() -> void:
	for i in P.count():
		var p: Dictionary = P.get_puzzle(i)
		var tag := str(p["id"])
		var key := P.key_move(p)
		var s := Session.new()
		s.start(p)
		var start_fen := R.to_fen(s.pos)
		if p["kind"] == "mate1":
			continue
		# Mid-puzzle: one correct move and the computer's reply are on the board.
		expect(s.play(key)["result"] == "correct", "%s: the key is accepted" % tag)
		s.apply_reply()
		var mid_fen := R.to_fen(s.pos)
		var d := s.to_dict()
		var r := Session.new()
		expect(r.restore(d), "%s: a mid-puzzle save restores" % tag)
		expect(R.to_fen(r.pos) == mid_fen and r.step == 1 and r.phase == "play",
			"%s: a restored mid-puzzle session matches" % tag)
		expect(r.played.size() == 1 and r.played[0] == key, "%s: the played moves survive" % tag)
		# Through JSON, as a save file would carry it (ints come back as floats).
		var parsed: Variant = JSON.parse_string(JSON.stringify(d))
		var rj := Session.new()
		expect(rj.restore(parsed) and R.to_fen(rj.pos) == mid_fen, "%s: a JSON save restores" % tag)
		expect(rj.undo() and R.to_fen(rj.pos) == start_fen and rj.step == 0,
			"%s: undo works on a restored session" % tag)
		# A wrong try pending at step 0 survives the round trip.
		var wrong := -1
		var fresh := Session.new()
		fresh.start(p)
		for m in fresh.legal_moves():
			if m != key:
				wrong = m
				break
		expect(wrong >= 0 and fresh.play(wrong)["result"] == "wrong", "%s: a wrong try is refused" % tag)
		var wd := fresh.to_dict()
		var wr := Session.new()
		expect(wr.restore(wd) and wr.phase == "wrong" and wr.wrong_move == wrong,
			"%s: a pending wrong try restores as wrong" % tag)
		expect(wr.undo() and wr.phase == "play" and R.to_fen(wr.pos) == start_fen,
			"%s: undo clears a restored wrong try" % tag)
