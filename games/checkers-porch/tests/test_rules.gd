extends SceneTree
## Rules and computer checks (DESIGN §Rules, §Opponents). Prints checks=N failures=M and
## quits 1 on any failure. The simulation runs 200 seeded June-vs-Walt games.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const SIM_GAMES := 200
const SIM_PLY_LIMIT := 400

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(540.0)
	watchdog.timeout.connect(func() -> void:
		push_error("rules test watchdog")
		quit(1))
	call_deferred("_run")


## An empty board with the given {index: value} pieces.
func _board(pieces: Dictionary) -> Array:
	var b: Array = []
	b.resize(32)
	b.fill(0)
	for k in pieces:
		b[k] = pieces[k]
	return b


func _has_path(moves: Array, path: Array) -> bool:
	for m in moves:
		if m["path"] == path:
			return true
	return false


func _geometry() -> void:
	expect(R.index_at(0, 1) == 0, "top-left dark square is index 0")
	expect(R.index_at(7, 0) == 28, "bottom-left dark square is index 28")
	expect(R.index_at(0, 0) == -1 and R.index_at(1, 1) == -1, "light squares are not playable")
	expect(R.col_of(4) == 0 and R.row_of(31) == 7, "row and column of indices 4 and 31")
	var round_trip := true
	for i in 32:
		round_trip = round_trip and R.index_at(R.row_of(i), R.col_of(i)) == i
	expect(round_trip, "index <-> (row, column) round trip for all 32 squares")


func _opening() -> void:
	var b := R.start()
	var dark := 0
	var light := 0
	for v in b:
		if v == 1:
			dark += 1
		elif v == -1:
			light += 1
	expect(dark == 12 and light == 12, "opening has 12 men a side")
	expect(b[0] == -1 and b[11] == -1 and b[12] == 0 and b[20] == 1 and b[31] == 1, "opening placement")
	expect(R.legal_moves(b, R.DARK, true).size() == 7, "dark has seven opening moves")
	expect(R.legal_moves(b, R.LIGHT, true).size() == 7, "light has seven opening moves")
	expect(R.winner(b, R.DARK, true) == 0, "no winner at the start")


func _men_and_kings() -> void:
	# Men move one diagonal forward only.
	var man := _board({16: 1})
	var moves := R.legal_moves(man, R.DARK, true)
	expect(moves.size() == 2, "dark man on row 4 has two forward steps")
	var all_forward := true
	for m in moves:
		all_forward = all_forward and R.row_of(m["path"][1]) < 4
	expect(all_forward, "dark men never step backward")
	var light := _board({16: -1})
	var down := true
	for m in R.legal_moves(light, R.LIGHT, true):
		down = down and R.row_of(m["path"][1]) > 4
	expect(down, "light men step down toward row 7")
	# A king steps in all four directions.
	var king := _board({13: 2})
	expect(R.legal_moves(king, R.DARK, true).size() == 4, "a king steps four ways")
	# Crowning on a simple move; the far row is row 0 for dark.
	var promote := _board({4: 1})
	var up := R.legal_moves(promote, R.DARK, true)
	expect(up.size() == 1 and up[0]["path"] == [4, 0] and up[0]["crowns"] == true, "man reaching row 0 is crowned")
	var light_mid := _board({16: -1})
	var lm := R.legal_moves(light_mid, R.LIGHT, true)
	expect(lm.size() == 2 and lm[0]["crowns"] == false, "light man on row 4 is not yet crowned")
	var light_row6 := R.legal_moves(_board({24: -1}), R.LIGHT, true)
	expect(light_row6.size() == 2 and light_row6[0]["crowns"] == true, "light man reaching row 7 is crowned")


func _captures() -> void:
	# One jump: dark man 21 over light 17 onto empty 14.
	var one := _board({21: 1, 17: -1})
	var jumps := R.legal_moves(one, R.DARK, true)
	expect(jumps.size() == 1 and jumps[0]["path"] == [21, 14] and jumps[0]["captures"] == [17],
		"a single jump is the only legal move when jumps are required")
	var casual := R.legal_moves(_board({21: 1, 17: -1, 16: 0}), R.DARK, false)
	expect(casual.size() >= 2, "casual play allows a simple move beside a jump")
	var required := R.legal_moves(_board({21: 1, 17: -1, 20: 1}), R.DARK, true)
	expect(required.size() == 1, "jumps are required even with other men free to step")
	# Men capture forward only: dark man on 14 cannot jump backward over 17 onto 21.
	var backward := _board({14: 1, 17: -1})
	expect(R.captures(backward, R.DARK).is_empty(), "men may not capture backward")
	# Kings capture in all four directions.
	var king := _board({14: 2, 17: -1})
	expect(R.captures(king, R.DARK).size() == 1, "a king captures backward")
	# A multi-jump must be finished: 21 over 17 to 14, then over 9 to 6.
	var double := _board({21: 1, 17: -1, 9: -1})
	var dj := R.captures(double, R.DARK)
	expect(dj.size() == 1 and dj[0]["path"] == [21, 14, 5] and dj[0]["captures"] == [17, 9],
		"a multi-jump continues until no jump remains")
	expect(not _has_path(dj, [21, 14]), "a multi-jump cannot stop halfway")
	# Crowning ends the move: the man lands on row 0 and would jump as a king backward.
	var crown := _board({8: 1, 5: -1, 6: -1, 10: 0})
	var cj := R.captures(crown, R.DARK)
	expect(cj.size() == 1 and cj[0]["path"] == [8, 1] and cj[0]["crowns"] == true,
		"a man that reaches the far row is crowned and its move ends")
	expect(not _has_path(cj, [8, 1, 10]), "crowning stops the jump even if a king could continue")


func _apply_and_end() -> void:
	var before := _board({21: 1, 17: -1, 30: 1})
	var snapshot := before.duplicate()
	var move: Dictionary = R.legal_moves(before, R.DARK, true)[0]
	var after: Array = R.apply(before, move)
	expect(before == snapshot, "apply never mutates the board it is given")
	expect(after[21] == 0 and after[17] == 0 and after[14] == 1 and after[30] == 1, "apply moves and removes the jumped piece")
	var crowned: Array = R.apply(_board({4: 1}), R.legal_moves(_board({4: 1}), R.DARK, true)[0])
	expect(crowned[0] == 2, "a crowned man becomes a king")
	expect(R.winner(after, R.LIGHT, true) == R.DARK, "light with no pieces loses")
	expect(R.winner(_board({}), R.DARK, true) == R.LIGHT, "dark with no pieces loses")
	# Blocked: the dark man on 28 is stuck behind its own man on 24; light still moves.
	var blocked := _board({28: 1, 24: 1, 20: -1, 21: -1, 17: -1})
	expect(R.legal_moves(blocked, R.DARK, true).is_empty(), "the blocked dark men have no move or jump")
	expect(R.winner(blocked, R.DARK, true) == R.LIGHT, "a side with no legal move loses")
	expect(R.winner(blocked, R.LIGHT, true) == 0, "the other side still has a move")
	var rec := R.record(R.start_history(), R.start(), R.legal_moves(R.start(), R.DARK, true)[0])
	expect(rec.size() == 2 and rec[1]["side"] == R.LIGHT and rec[1]["progress"] == true, "a man move is progress")
	var kings := _board({13: 2, 0: -1})
	var kmove: Dictionary = R.legal_moves(kings, R.DARK, true)[0]
	var krec := R.record(R.start_history(), kings, kmove)
	expect(krec[1]["progress"] == false, "a king step is not progress")
	var cap := _board({21: 1, 17: -1})
	var crec := R.record(R.start_history(), cap, R.legal_moves(cap, R.DARK, true)[0])
	expect(crec[1]["progress"] == true, "a capture is progress")


func _draws() -> void:
	var quiet_81: Array = []
	for k in 81:
		var b: Array = []
		b.resize(32)
		b.fill(0)
		b[0] = k + 3
		quiet_81.append({"board": b, "side": R.DARK if k % 2 == 0 else R.LIGHT, "progress": false})
	expect(R.is_draw(quiet_81), "80 plies with no capture and no man move is a draw")
	expect(not R.is_draw(quiet_81.slice(0, 80)), "79 quiet plies is not yet a draw")
	var reset := quiet_81.duplicate(true)
	reset[40]["progress"] = true
	expect(not R.is_draw(reset), "a man move or capture resets the quiet count")
	var a := R.start()
	var b2 := _board({0: -1, 31: 1})
	var rep := [R.entry(a, R.DARK, false), R.entry(b2, R.LIGHT, true), R.entry(a, R.DARK, true),
		R.entry(b2, R.LIGHT, true), R.entry(a, R.DARK, true)]
	expect(R.is_draw(rep), "a third occurrence of a position is a draw")
	expect(not R.is_draw(rep.slice(0, 4)), "two occurrences are not yet a draw")


## Every computed move must be legal and within the node and time budget.
func _ai_checks() -> void:
	var b := R.start()
	for level in [0, 1, 2]:
		var pick: Dictionary = AI.choose(b, R.DARK, true, level, RandomNumberGenerator.new())
		expect(R.legal_moves(b, R.DARK, true).has(pick["move"]), "level %d chooses a legal move" % level)
		expect(int(pick["nodes"]) <= AI.NODE_BUDGET + 1, "level %d stays under the node budget" % level)
		expect(int(pick["ms"]) <= AI.TIME_BUDGET_MS + 60, "level %d stays near the time budget (%d ms)" % [level, pick["ms"]])
	var r1 := RandomNumberGenerator.new()
	r1.seed = 42
	var r2 := RandomNumberGenerator.new()
	r2.seed = 42
	expect(AI.choose(b, R.DARK, true, 0, r1)["move"] == AI.choose(b, R.DARK, true, 0, r2)["move"],
		"June is deterministic for a seed")
	var stuck := _board({28: 1, 24: 1, 20: -1, 21: -1, 17: -1})
	expect(AI.choose(stuck, R.DARK, true, 1)["move"].is_empty(), "no legal move gives an empty pick")


## 200 seeded June-vs-Walt games. Each must end in a win or a draw within 400 plies,
## and every move played must be in legal_moves.
func _simulate() -> String:
	var wins := 0
	var draws := 0
	var longest := 0
	var bad := 0
	var worst_ms := 0
	var total_ms := 0
	var moves_total := 0
	for g in SIM_GAMES:
		var june_dark := g % 2 == 0
		var jrng := RandomNumberGenerator.new()
		jrng.seed = 1000 + g
		var board: Array = R.start()
		var side: int = R.DARK
		var history: Array = R.start_history()
		var plies := 0
		var ended := false
		while plies < SIM_PLY_LIMIT:
			var w: int = R.winner(board, side, true)
			if w != 0:
				wins += 1
				ended = true
				break
			if R.is_draw(history):
				draws += 1
				ended = true
				break
			var is_june := (side == R.DARK) == june_dark
			var level := 0 if is_june else 1
			var pick: Dictionary = AI.choose(board, side, true, level, jrng if is_june else null)
			var mv: Dictionary = pick["move"]
			if not R.legal_moves(board, side, true).has(mv):
				bad += 1
				break
			worst_ms = maxi(worst_ms, int(pick["ms"]))
			total_ms += int(pick["ms"])
			moves_total += 1
			history = R.record(history, board, mv)
			board = R.apply(board, mv)
			side = -side
			plies += 1
		longest = maxi(longest, plies)
		if not ended:
			bad += 1
	expect(bad == 0, "every simulated game ends in a win or draw within %d plies with legal moves (bad %d)" % [SIM_PLY_LIMIT, bad])
	expect(wins + draws == SIM_GAMES, "all %d games finished (wins %d, draws %d)" % [SIM_GAMES, wins, draws])
	var avg := float(total_ms) / maxf(1.0, float(moves_total))
	return "sim games=%d wins=%d draws=%d longest_ply=%d moves=%d avg_ms=%.1f worst_ms=%d" % [SIM_GAMES, wins, draws, longest, moves_total, avg, worst_ms]


func _run() -> void:
	_geometry()
	_opening()
	_men_and_kings()
	_captures()
	_apply_and_end()
	_draws()
	_ai_checks()
	var sim_line := _simulate()
	print(sim_line)
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
