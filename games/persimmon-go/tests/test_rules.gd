extends SceneTree
## Every rule in DESIGN.md "Rules as built", hand-made positions, and a seeded random-game
## simulation. Prints one final line: checks=N failures=M. Exit 1 on any failure.

const R = preload("res://scripts/rules.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	test_geometry()
	test_new_game()
	test_from_position()
	test_capture_single()
	test_capture_several()
	test_capture_edge_corner()
	test_capture_two_groups()
	test_suicide_refused()
	test_suicide_looking_capture()
	test_simple_ko()
	test_superko_cycle()
	test_pass_and_count_open()
	test_count_neutral_and_komi()
	test_count_dead_stones()
	test_replay()
	test_preview()
	test_queries()
	test_random_games()
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func pt(row: int, col: int) -> int:
	return row * 9 + col


func empty_board() -> Array:
	var board: Array = []
	board.resize(81)
	board.fill(0)
	return board


func board_of(black: Array, white: Array) -> Array:
	var board := empty_board()
	for p in black:
		board[p] = 1
	for p in white:
		board[p] = 2
	return board


func sorted_of(list: Array) -> Array:
	var copy: Array = list.duplicate()
	copy.sort()
	return copy


## Plays a move that must be legal. A refusal is a failure.
func must(st: Dictionary, code: int, what: String) -> Dictionary:
	var nxt: Dictionary = R.play(st, code)
	expect(not is_same(nxt, st), "legal move refused: " + what)
	return nxt


## Plays a move that must be refused: the same object comes back, and the reason matches.
func refused(st: Dictionary, code: int, why: String, what: String) -> void:
	var nxt: Dictionary = R.play(st, code)
	expect(is_same(nxt, st), "illegal move was accepted: " + what)
	if code < R.PASS:
		var got: String = R.why_not(st, code)
		expect(got == why, "%s: expected reason %s, got %s" % [what, why, got])


func test_geometry() -> void:
	expect(sorted_of(R.neighbours(0)) == [1, 9], "corner 0 touches 1 and 9")
	expect(sorted_of(R.neighbours(40)) == [31, 39, 41, 49], "centre touches four points")
	expect(sorted_of(R.neighbours(4)) == [3, 5, 13], "edge point touches three")
	var links := 0
	for p in 81:
		links += R.neighbours(p).size()
		for q in R.neighbours(p):
			expect(R.neighbours(q).has(p), "adjacency is symmetric")
	expect(links == 288, "144 links, counted from both ends")


func test_new_game() -> void:
	var st: Dictionary = R.new_game(0)
	expect(st["board"] == empty_board(), "head 0 starts empty")
	expect(st["turn"] == 0, "head 0: black moves first")
	expect(st["log"].is_empty(), "empty log at start")
	expect(st["caps"] == [0, 0] and st["passes"] == 0, "fresh counters")
	expect(st["counting"] == false, "not counting at start")
	expect(st["seen"].size() == 1, "start position is in seen")
	var heads := {
		2: [pt(2, 6), pt(6, 2)],
		3: [pt(2, 6), pt(6, 2), pt(6, 6)],
		4: [pt(2, 6), pt(6, 2), pt(6, 6), pt(2, 2)],
	}
	for head in heads:
		var hs: Dictionary = R.new_game(head)
		var stones: Array = []
		for p in 81:
			if hs["board"][p] != 0:
				stones.append(p)
		expect(sorted_of(stones) == sorted_of(heads[head]), "head %d stones" % head)
		expect(hs["board"][pt(2, 6)] == 1, "head stones are black")
		expect(hs["turn"] == 1, "white moves first after a head start")
		expect(hs["head"] == head, "head recorded")
		expect(hs["seen"].size() == 1, "head start position is in seen")
	expect(R.new_game(5)["head"] == 0, "unknown head falls back to 0")


func test_from_position() -> void:
	var st: Dictionary = R.from_position([pt(0, 0)], [pt(8, 8)], 1)
	expect(st["turn"] == 1 and st["head"] == 0 and st["log"].is_empty(), "from_position: turn, head 0, empty log")
	expect(st["seen"].size() == 1, "from_position seeds seen with the start position")
	expect(st["board"][0] == 1 and st["board"][80] == 2, "stones placed")


func test_capture_single() -> void:
	var st := R.from_position([pt(3, 4), pt(5, 4), pt(4, 3)], [pt(4, 4)], 0)
	var nxt := must(st, pt(4, 5), "single-stone capture")
	expect(nxt["board"][pt(4, 4)] == 0, "single white stone taken")
	expect(nxt["board"][pt(4, 5)] == 1, "capturing stone stays")
	expect(nxt["caps"] == [1, 0], "black took one")
	expect(nxt["turn"] == 1 and nxt["log"] == [pt(4, 5)], "turn passes; log records the point")
	expect(nxt["passes"] == 0, "a stone resets passes")
	refused(st, pt(4, 4), "taken", "occupied point")


func test_capture_several() -> void:
	var st := R.from_position(
		[pt(3, 4), pt(3, 5), pt(5, 4), pt(5, 5), pt(4, 3)],
		[pt(4, 4), pt(4, 5)], 0)
	var nxt := must(st, pt(4, 6), "two-stone capture")
	expect(nxt["board"][pt(4, 4)] == 0 and nxt["board"][pt(4, 5)] == 0, "both white stones taken")
	expect(nxt["caps"] == [2, 0], "black took two")


func test_capture_edge_corner() -> void:
	var edge := R.from_position([pt(0, 3), pt(1, 4)], [pt(0, 4)], 0)
	var took_edge := must(edge, pt(0, 5), "edge capture")
	expect(took_edge["board"][pt(0, 4)] == 0 and took_edge["caps"] == [1, 0], "edge stone taken")
	var corner := R.from_position([pt(1, 0)], [pt(0, 0)], 0)
	var took_corner := must(corner, pt(0, 1), "corner capture")
	expect(took_corner["board"][0] == 0 and took_corner["caps"] == [1, 0], "corner stone taken")


func test_capture_two_groups() -> void:
	var st := R.from_position(
		[pt(3, 3), pt(5, 3), pt(4, 2), pt(3, 5), pt(5, 5), pt(4, 6)],
		[pt(4, 3), pt(4, 5)], 0)
	var nxt := must(st, pt(4, 4), "one move takes two groups")
	expect(nxt["board"][pt(4, 3)] == 0 and nxt["board"][pt(4, 5)] == 0, "both groups taken")
	expect(nxt["caps"] == [2, 0], "two groups counted")


func test_suicide_refused() -> void:
	var st := R.from_position([], [pt(0, 1), pt(1, 0)], 0)
	refused(st, pt(0, 0), "breath", "suicide into a point with no breath")
	expect(R.preview(st, pt(0, 0))["why"] == "breath", "preview names the suicide")


func test_suicide_looking_capture() -> void:
	# Black at 0 has no breath before it captures, but both white stones lose their last breath.
	var st := R.from_position([pt(0, 2), pt(1, 1), pt(2, 0)], [pt(0, 1), pt(1, 0)], 0)
	var nxt := must(st, pt(0, 0), "capture that looks like suicide")
	expect(nxt["board"][pt(0, 1)] == 0 and nxt["board"][pt(1, 0)] == 0, "both white stones taken")
	expect(nxt["caps"] == [2, 0], "two taken")
	var pv: Dictionary = R.preview(st, pt(0, 0))
	expect(pv["why"] == "" and pv["takes"] == [pt(0, 1), pt(1, 0)], "preview shows both takes")
	expect(pv["breaths"] == [pt(0, 1), pt(1, 0)], "breaths of the new stone after the captures")


func test_simple_ko() -> void:
	var st := R.from_position(
		[pt(2, 3), pt(4, 3), pt(3, 2)],
		[pt(2, 4), pt(4, 4), pt(3, 5), pt(3, 3)], 0)
	var took := must(st, pt(3, 4), "ko capture")
	expect(took["caps"] == [1, 0] and took["board"][pt(3, 3)] == 0, "ko captures the stone")
	expect(not R.legal_moves(took).has(pt(3, 3)), "the retake is not a legal move")
	refused(took, pt(3, 3), "repeat", "immediate ko recapture")
	var white_elsewhere := must(took, pt(7, 7), "white plays elsewhere")
	var black_elsewhere := must(white_elsewhere, pt(8, 8), "black plays elsewhere")
	var retake := must(black_elsewhere, pt(3, 3), "ko recapture after a play elsewhere")
	expect(retake["caps"] == [1, 1], "the recapture counted for white")


## Real six-ply superko cycle through three ko shapes (A and C black-type, B white-type).
## Ply 1 black 11 takes 10; ply 2 white 16 takes 15; ply 3 black 58 takes 57;
## ply 4 white 10 retakes 11; ply 5 black 15 retakes 16; ply 6 white 57 retakes 58.
## Each of plies 2 to 5 recaptures at a point other than the one just taken, so simple ko
## allows them. Ply 6 restores the start position, and superko refuses it.
func test_superko_cycle() -> void:
	var st := R.from_position(
		[1, 9, 19, 15, 7, 25, 17, 48, 66, 56],
		[10, 2, 20, 12, 6, 24, 14, 57, 49, 67, 59], 0)
	var p1 := must(st, 11, "ply 1: black takes ko A")
	var p2 := must(p1, 16, "ply 2: white takes ko B")
	var p3 := must(p2, 58, "ply 3: black takes ko C")
	var p4 := must(p3, 10, "ply 4: white retakes ko A")
	var p5 := must(p4, 15, "ply 5: black retakes ko B")
	expect(p5["caps"] == [3, 2], "five captures before the refused ply")
	expect(p5["board"][57] == 0 and p5["board"][58] == 1, "ko C is still open for white to retake")
	refused(p5, 57, "repeat", "ply 6 restores the start position")
	expect(not R.legal_moves(p5).has(57), "the superko point is not a legal move")
	var w70 := must(p5, pt(7, 7), "white plays elsewhere, which is allowed")
	var b80 := must(w70, pt(8, 8), "black plays elsewhere")
	var late := must(b80, 57, "the same point after plays elsewhere")
	expect(late["caps"] == [3, 3], "white's take counted after the elsewhere plays")


func test_pass_and_count_open() -> void:
	var st: Dictionary = R.new_game(0)
	var p1: Dictionary = R.play(st, R.PASS)
	expect(not is_same(p1, st), "a pass is legal")
	expect(p1["turn"] == 1 and p1["passes"] == 1 and p1["counting"] == false, "first pass: turn flips")
	expect(p1["board"] == st["board"], "a pass leaves the board")
	expect(p1["log"] == [R.PASS], "pass is logged")
	var p2: Dictionary = R.play(p1, R.PASS)
	expect(p2["counting"] == true and p2["passes"] == 2 and p2["turn"] == 0, "two passes open the count")
	refused(p2, 5, "counting", "stone while counting")
	expect(is_same(R.play(p2, R.PASS), p2), "pass refused while counting")
	expect(R.legal_moves(p2).is_empty(), "no point moves while counting")
	var on: Dictionary = R.play(p2, R.PLAY_ON)
	expect(on["counting"] == false and on["passes"] == 0, "play on leaves the count")
	expect(on["turn"] == 0, "play on keeps the side to move")
	expect(on["log"] == [R.PASS, R.PASS, R.PLAY_ON], "play on is logged")
	expect(is_same(R.play(on, R.PLAY_ON), on), "play on refused when not counting")
	var again: Dictionary = R.play(on, R.PASS)
	expect(again["passes"] == 1 and again["counting"] == false, "one pass after play on does not open the count")
	var stone: Dictionary = must(p1, pt(4, 4), "stone after one pass")
	expect(stone["passes"] == 0, "a stone resets the pass count")
	var white_head: Dictionary = R.new_game(2)
	var w1: Dictionary = R.play(white_head, R.PASS)
	var w2: Dictionary = R.play(w1, R.PASS)
	var w_on: Dictionary = R.play(w2, R.PLAY_ON)
	expect(w_on["turn"] == 1, "with a head start play on keeps white to move")


func test_count_neutral_and_komi() -> void:
	var black_wall: Array = []
	var white_wall: Array = []
	for r in 9:
		black_wall.append(pt(r, 2))
		white_wall.append(pt(r, 6))
	var board := board_of(black_wall, white_wall)
	var before: Array = board.duplicate()
	var c: Dictionary = R.count(board, [], 0)
	expect(c["black"] == 27, "9 stones and 18 points that only black surrounds")
	expect(c["white"] == 33.5, "9 stones, 18 points and 6.5 komi")
	expect(c["winner"] == 1 and c["margin"] == 6.5, "white wins by 6.5")
	expect(c["owner"][pt(4, 4)] == 0, "the middle region is neutral")
	expect(c["owner"][pt(0, 0)] == 1 and c["owner"][pt(0, 8)] == 2, "regions owned by their wall")
	expect(board == before, "count does not change the board")
	var c2: Dictionary = R.count(board, [], 2)
	expect(c2["white"] == 27.5 and c2["margin"] == 0.5 and c2["winner"] == 1, "head start komi is 0.5")
	expect(R.komi(0) == 6.5, "komi with no head start")
	for head in [2, 3, 4]:
		expect(R.komi(head) == 0.5, "komi with head start %d" % head)


func test_count_dead_stones() -> void:
	# Rows 3 and 5 are full walls; a dead white stone sits in the neutral row between them.
	var walls := board_of(
		_row(3), _row(5) + [pt(4, 4)])
	var dead_wall: Dictionary = R.count(walls, [pt(4, 4)], 0)
	expect(dead_wall["owner"][pt(4, 4)] == 0, "a dead stone between two walls is neutral")
	expect(dead_wall["black"] == 36 and dead_wall["white"] == 42.5, "dead stone between walls: 36 black, 42.5 white")
	var black_wall: Array = []
	var white_wall: Array = []
	for r in 9:
		black_wall.append(pt(r, 2))
		white_wall.append(pt(r, 6))
	# A black stone in white's area, alive: its region is neutral.
	var alive := board_of(black_wall + [pt(4, 8)], white_wall)
	var c_alive: Dictionary = R.count(alive, [], 0)
	expect(c_alive["black"] == 28 and c_alive["white"] == 15.5, "a live stone in white's area makes its region neutral")
	# The same stone marked dead counts as empty area for white.
	var c_dead: Dictionary = R.count(alive, [pt(4, 8)], 0)
	expect(c_dead["black"] == 27 and c_dead["white"] == 33.5, "dead black stone counts for white")
	expect(c_dead["owner"][pt(4, 8)] == 2, "the dead point is white's")
	expect(alive[pt(4, 8)] == 1, "count leaves the dead stone on the board it was given")
	# A white stone inside black's area, marked dead, counts for black.
	var inside := board_of(black_wall, white_wall + [pt(4, 0)])
	var c_inside: Dictionary = R.count(inside, [pt(4, 0)], 0)
	expect(c_inside["black"] == 27 and c_inside["white"] == 33.5, "dead white stone counts for black")
	expect(c_inside["owner"][pt(4, 0)] == 1, "the dead point is black's")


## The points of one row, as a list.
func _row(r: int) -> Array:
	var list: Array = []
	for c in 9:
		list.append(pt(r, c))
	return list


func test_replay() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for head in [0, 2]:
		var st: Dictionary = R.new_game(head)
		for i in 60:
			var moves: Array = R.legal_moves(st)
			var code: int = R.PASS
			if not moves.is_empty():
				code = moves[rng.randi() % moves.size()]
			st = R.play(st, code)
		var replayed: Dictionary = R.replay(head, st["log"])
		expect(var_to_str(replayed) == var_to_str(st), "replay equals the state (head %d)" % head)
		var floats: Array = []
		for entry in st["log"]:
			floats.append(float(entry))
		expect(var_to_str(R.replay(head, floats)) == var_to_str(st), "replay accepts JSON floats (head %d)" % head)
	expect(R.replay(0, [81.0, 81.0, 82.0, 0.0])["log"] == [81, 81, 82, 0], "float codes are stored as ints")
	expect(R.replay(0, []) == R.new_game(0), "an empty log gives the new game")
	expect(R.replay(0, null).is_empty(), "null log is rejected")
	expect(R.replay(0, "12").is_empty(), "string log is rejected")
	expect(R.replay(0, [0.5]).is_empty(), "fractional float rejected")
	expect(R.replay(0, [NAN]).is_empty(), "NaN rejected")
	expect(R.replay(0, [INF]).is_empty(), "infinity rejected")
	expect(R.replay(0, [-1]).is_empty(), "negative code rejected")
	expect(R.replay(0, [83]).is_empty(), "code above PLAY_ON rejected")
	expect(R.replay(0, [1e30]).is_empty(), "huge float rejected")
	expect(R.replay(0, ["5"]).is_empty(), "string element rejected")
	expect(R.replay(0, [null]).is_empty(), "null element rejected")
	expect(R.replay(0, [true]).is_empty(), "bool element rejected")
	expect(R.replay(0, [0, 0]).is_empty(), "occupied point rejected")
	expect(R.replay(0, [82]).is_empty(), "play on rejected when not counting")
	expect(R.replay(0, [81, 81, 0]).is_empty(), "stone while counting rejected")
	expect(R.replay(5, []).is_empty(), "unknown head rejected")


func test_preview() -> void:
	var st := R.from_position([pt(3, 4), pt(5, 4), pt(4, 3)], [pt(4, 4)], 0)
	var pv: Dictionary = R.preview(st, pt(4, 5))
	expect(pv["why"] == "" and pv["takes"] == [pt(4, 4)], "preview names the take")
	expect(pv["breaths"] == sorted_of([pt(3, 5), pt(4, 4), pt(4, 6), pt(5, 5)]), "preview breaths after the move")
	var taken: Dictionary = R.preview(st, pt(4, 4))
	expect(taken["why"] == "taken" and taken["takes"].is_empty() and taken["breaths"].is_empty(), "taken point preview is empty")
	expect(R.preview(st, 82)["why"] == "range", "range preview")
	var ko := R.from_position(
		[pt(2, 3), pt(4, 3), pt(3, 2)],
		[pt(2, 4), pt(4, 4), pt(3, 5), pt(3, 3)], 0)
	var took := must(ko, pt(3, 4), "ko capture for preview")
	var ko_pv: Dictionary = R.preview(took, pt(3, 3))
	expect(ko_pv["why"] == "repeat" and ko_pv["takes"] == [pt(3, 4)], "preview shows the repeat and the take")
	var paused: Dictionary = R.play(R.play(R.new_game(0), R.PASS), R.PASS)
	expect(R.preview(paused, 5)["why"] == "counting", "counting preview")


func test_queries() -> void:
	var st := R.new_game(0)
	expect(R.why_not(st, -1) == "range" and R.why_not(st, 81) == "range", "range for off-board points")
	expect(R.legal_moves(st).size() == 81, "every point is legal on an empty board")
	expect(R.last_point(st) == -1, "no last point at the start")
	var played := R.play(R.play(st, 40), R.PASS)
	expect(R.last_point(played) == 40, "last point skips passes")
	var stones := board_of([], [pt(4, 4), pt(4, 5)])
	var g: Dictionary = R.group(stones, pt(4, 4))
	expect(g["stones"] == [40, 41], "group stones sorted")
	expect(g["breaths"] == sorted_of([31, 32, 39, 42, 49, 50]), "group breaths sorted")
	expect(R.group(stones, 0) == {"stones": [], "breaths": []}, "empty point has no group")
	expect(R.group(stones, 200) == {"stones": [], "breaths": []}, "off-board point has no group")


## Seeded random games: random legal moves that do not fill a single-point own eye.
func choose(st: Dictionary, rng: RandomNumberGenerator) -> int:
	if st["counting"]:
		return R.PLAY_ON
	if rng.randf() < 0.03:
		return R.PASS
	var me: int = int(st["turn"]) + 1
	for attempt in 200:
		var p: int = rng.randi_range(0, 80)
		if st["board"][p] != R.EMPTY:
			continue
		var eye := true
		for n in R.neighbours(p):
			if st["board"][n] != me:
				eye = false
				break
		if eye:
			continue
		if R.why_not(st, p) == "":
			return p
	return R.PASS


func check_board(st: Dictionary, placed: Array) -> void:
	var board: Array = st["board"]
	var black := 0
	var white := 0
	var visited := PackedByteArray()
	visited.resize(81)
	visited.fill(0)
	for p in 81:
		if board[p] == 1:
			black += 1
		elif board[p] == 2:
			white += 1
	for p in 81:
		if board[p] == 0 or visited[p] == 1:
			continue
		var g: Dictionary = R.group(board, p)
		for q in g["stones"]:
			visited[q] = 1
		expect(not (g["breaths"] as Array).is_empty(), "a group on the board has no breath")
	var caps: Array = st["caps"]
	expect(placed[1] - white == caps[0], "white stones missing differ from black captures")
	expect(placed[0] - black == caps[1], "black stones missing differ from white captures")


func check_preview(st: Dictionary, code: int, before_board: Array, nxt: Dictionary) -> void:
	var pv: Dictionary = R.preview(st, code)
	expect(pv["why"] == "", "preview refuses a legal move")
	var takes: Array = []
	for q in 81:
		if before_board[q] != 0 and nxt["board"][q] == 0:
			takes.append(q)
	expect(pv["takes"] == takes, "preview takes differ from play")
	expect(pv["breaths"] == R.group(nxt["board"], code)["breaths"], "preview breaths differ from play")


func test_random_games() -> void:
	var total_moves := 0
	var games_counted := 0
	for g in 200:
		var head: int = [0, 2, 3, 4][g % 4]
		var rng := RandomNumberGenerator.new()
		rng.seed = 7919 * (g + 1)
		var st: Dictionary = R.new_game(head)
		var placed: Array = [head, 0]
		for m in 300:
			if st["counting"] and rng.randf() < 0.5:
				break
			var mover: int = st["turn"]
			var code: int = choose(st, rng)
			var before_hash: int = hash(st)
			var before_board: Array = (st["board"] as Array).duplicate()
			var nxt: Dictionary = R.play(st, code)
			expect(hash(st) == before_hash, "play changed its input state")
			expect(not is_same(nxt, st), "chosen move was refused")
			if code < R.PASS:
				placed[mover] += 1
				check_preview(st, code, before_board, nxt)
			check_board(nxt, placed)
			st = nxt
			total_moves += 1
		var c: Dictionary = R.count(st["board"], [], head)
		expect(float(c["black"]) + float(c["white"]) - R.komi(head) <= 81.0, "count exceeds the board")
		expect(c["margin"] == absf(float(c["black"]) - float(c["white"])), "margin is the absolute difference")
		expect(c["winner"] == (0 if float(c["black"]) > float(c["white"]) else 1), "winner matches the larger total")
		var dead: Array = []
		for p in 81:
			if st["board"][p] == 1:
				dead.append(p)
				break
		var before_count: Array = (st["board"] as Array).duplicate()
		var cd: Dictionary = R.count(st["board"], dead, head)
		expect(st["board"] == before_count, "count changed the board")
		if not dead.is_empty():
			var lifted: Array = (st["board"] as Array).duplicate()
			lifted[dead[0]] = 0
			expect(var_to_str(cd) == var_to_str(R.count(lifted, [], head)), "a dead stone counts like the empty point it leaves")
		expect(var_to_str(R.replay(head, st["log"])) == var_to_str(st), "replay differs from the simulated game")
		if g % 10 == 0:
			var floats: Array = []
			for entry in st["log"]:
				floats.append(float(entry))
			expect(var_to_str(R.replay(head, floats)) == var_to_str(st), "float replay differs")
		if st["counting"]:
			games_counted += 1
	print("sim_moves=%d games_ended_by_count=%d" % [total_moves, games_counted])
