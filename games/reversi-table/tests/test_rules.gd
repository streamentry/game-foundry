extends SceneTree
## Rules and computer checks (DESIGN §Rules, §Opponents, §Simulation test). Prints
## checks=N failures=M and quits 1 on any failure.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const SIM_IRIS_MAREK_GAMES := 200
const SIM_ODILE_GAMES := 10
const SIM_PLY_LIMIT := 70
const MOVE_BUDGET_MS := 600
const RANDOM_POSITIONS := 500

var checks: int = 0
var failures: int = 0
var sim_worst_ms: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(400.0)
	watchdog.timeout.connect(func() -> void:
		push_error("rules test watchdog")
		quit(1))
	call_deferred("_run")


## An empty board with the given {cell: value} discs.
func _board(pieces: Dictionary) -> Array:
	var b: Array = []
	b.resize(64)
	b.fill(0)
	for k in pieces:
		b[int(k)] = int(pieces[k])
	return b


## Moves as [cell, flips] pairs, for comparing with the naive scanner.
func _pairs(moves: Array) -> Array:
	var out: Array = []
	for m in moves:
		out.append([int(m["cell"]), m["flips"]])
	return out


## Independent flip scanner: walks every direction from every empty cell.
func _naive(board: Array, side: int) -> Array:
	var out: Array = []
	for cell in 64:
		if board[cell] != 0:
			continue
		var r: int = cell >> 3
		var c: int = cell & 7
		var flipped: Array = []
		for dr in [-1, 0, 1]:
			for dc in [-1, 0, 1]:
				if dr == 0 and dc == 0:
					continue
				var run: Array = []
				var rr: int = r + dr
				var cc: int = c + dc
				while rr >= 0 and rr < 8 and cc >= 0 and cc < 8:
					var idx: int = rr * 8 + cc
					var v: int = board[idx]
					if v == 0:
						break
					if v == side:
						if not run.is_empty():
							flipped.append_array(run)
						break
					run.append(idx)
					rr += dr
					cc += dc
		if not flipped.is_empty():
			flipped.sort()
			out.append([cell, flipped])
	return out


func _start_layout() -> void:
	var b: Array = R.start()
	expect(b.size() == 64, "start board has 64 cells")
	expect(R.count(b, R.INK) == 2 and R.count(b, R.BONE) == 2, "start has two discs of each colour")
	expect(b[27] == R.BONE and b[36] == R.BONE, "Bone starts on d4 (27) and e5 (36)")
	expect(b[28] == R.INK and b[35] == R.INK, "Ink starts on e4 (28) and d5 (35)")
	expect(R.empties(b) == 60, "start has 60 empty cells")
	expect(not R.is_over(b), "start is not over")
	expect(R.winner(b) == 0, "no winner at the start")


func _opening() -> void:
	var b: Array = R.start()
	var ink: Array = R.legal_moves(b, R.INK)
	var cells: Array = []
	for m in ink:
		cells.append(int(m["cell"]))
	expect(cells == [19, 26, 37, 44], "Ink's opening moves are 19, 26, 37, 44 (got %s)" % [str(cells)])
	expect(ink[0]["flips"] == [27], "Ink on 19 flips 27")
	expect(ink[1]["flips"] == [27], "Ink on 26 flips 27")
	expect(ink[2]["flips"] == [36], "Ink on 37 flips 36")
	expect(ink[3]["flips"] == [36], "Ink on 44 flips 36")
	var bone_cells: Array = []
	for m in R.legal_moves(b, R.BONE):
		bone_cells.append(int(m["cell"]))
	expect(bone_cells == [20, 29, 34, 43], "Bone's opening moves are 20, 29, 34, 43")


func _apply_rules() -> void:
	var b: Array = R.start()
	var before: Array = b.duplicate()
	var after: Array = R.apply(b, R.INK, 19)
	expect(b == before, "apply never mutates its input")
	expect(after[19] == R.INK and after[27] == R.INK, "apply places the disc and flips 27")
	expect(R.count(after, R.INK) == 4 and R.count(after, R.BONE) == 1, "after Ink 19: 4 Ink, 1 Bone")
	expect(R.apply(b, R.INK, 0) == before, "illegal apply on an empty cell returns an unchanged copy")
	expect(R.apply(b, R.INK, 27) == before, "apply on an occupied cell returns an unchanged copy")
	expect(R.apply(b, R.BONE, 19) == before, "Bone cannot play 19 on the opening board")


func _multi_direction() -> void:
	# Placing Ink on 27 flips right (28), down (35) and up-left (18) at once.
	var b := _board({18: R.BONE, 9: R.INK, 28: R.BONE, 29: R.INK, 35: R.BONE, 43: R.INK})
	var found: Dictionary = {}
	for m in R.legal_moves(b, R.INK):
		if int(m["cell"]) == 27:
			found = m
	expect(not found.is_empty(), "cell 27 is legal for Ink")
	expect(found.get("flips", []) == [18, 28, 35], "three directions flip together, sorted (got %s)" % [str(found.get("flips", []))])
	var after: Array = R.apply(b, R.INK, 27)
	expect(after[18] == R.INK and after[28] == R.INK and after[35] == R.INK, "all three flipped discs turn Ink")


func _no_flip_across_gap() -> void:
	# Ink on 24 and 22 hides a gap: Bone 27, empty 26, Bone 25, Ink 24. Placing on 28 must not flip 27.
	var b := _board({24: R.INK, 25: R.BONE, 27: R.BONE})
	var legal := false
	for m in R.legal_moves(b, R.INK):
		if int(m["cell"]) == 28:
			legal = true
	expect(not legal, "a gap (empty cell) stops a run: 28 is not legal across 27 and 26")
	var gapped := _board({24: R.INK, 25: R.BONE, 26: R.BONE, 27: R.BONE})
	expect(R.flips_at(gapped, R.INK, 28) == [25, 26, 27], "a solid run of Bone is flipped to the closing Ink")


func _edges_and_corners() -> void:
	# Corner: Ink on 0 flips the Bone on 1 against Ink on 2.
	var corner := _board({1: R.BONE, 2: R.INK})
	expect(R.flips_at(corner, R.INK, 0) == [1], "corner placement flips along the top edge")
	# Edge run: Ink on 2, Bone on 3-5, Ink places on 6.
	var edge := _board({2: R.INK, 3: R.BONE, 4: R.BONE, 5: R.BONE})
	expect(R.flips_at(edge, R.INK, 6) == [3, 4, 5], "edge placement flips the whole run")
	# Bottom-right corner with a diagonal run: Bone 54, Ink 45 closes at 63.
	var diag := _board({54: R.BONE, 45: R.INK})
	expect(R.flips_at(diag, R.INK, 63) == [54], "corner placement flips along the diagonal")
	# Wrap-around must not happen: Bone on 7 and Ink on 8 are different rows.
	var wrap := _board({7: R.BONE, 8: R.INK})
	expect(R.flips_at(wrap, R.INK, 6) == [], "no flips wrap from one row to the next")


func _passes_and_end() -> void:
	# Ink has a move on 2 (flipping 1); Bone has none: the only Bone discs cannot be closed.
	var b := _board({0: R.INK, 1: R.BONE})
	expect(R.has_move(b, R.INK), "Ink has a move in the pass position")
	expect(not R.has_move(b, R.BONE), "Bone has no move in the pass position")
	expect(R.next_side(b, R.INK) == R.INK, "after Ink moves, Bone passes and Ink moves again")
	expect(R.next_side(R.start(), R.INK) == R.BONE, "next side after the opening is Bone")
	expect(R.next_side(R.start(), R.BONE) == R.INK, "next side after Bone's turn is Ink")
	expect(R.next_side(_board({0: R.INK}), R.INK) == 0, "one colour wiped out: next side is 0")
	# Full board: game over.
	var full: Array = []
	full.resize(64)
	for i in 64:
		full[i] = R.INK if (i + (i >> 3)) % 2 == 0 else R.BONE
	expect(R.is_over(full), "a full board is over")
	expect(R.next_side(full, R.INK) == 0, "next side is 0 when over")
	expect(R.count(full, R.INK) == 32 and R.count(full, R.BONE) == 32, "checkerboard is 32 each")
	expect(R.winner(full) == 0, "equal counts are a draw")
	# Colour wiped out with empties left: over, Ink wins on count.
	var wiped := _board({0: R.INK})
	expect(R.is_over(wiped), "game over when Bone has no discs and Ink cannot move")
	expect(R.winner(wiped) == R.INK, "Ink wins with more discs")
	expect(R.winner(_board({0: R.BONE})) == R.BONE, "Bone wins with more discs")
	expect(R.winner(_board({0: R.BONE, 63: R.INK})) == 0, "one disc each is a draw once over")
	# Not over: a winner is reported only once the game is over.
	expect(R.winner(R.start()) == 0, "no winner while the game is still on")


func _random_positions() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261220
	var mismatches := 0
	var bit_mismatches := 0
	for g in RANDOM_POSITIONS:
		var board: Array = R.start()
		var side: int = R.INK
		var steps: int = rng.randi_range(0, 62)
		for s in steps:
			if R.is_over(board):
				break
			var moves: Array = R.legal_moves(board, side)
			if moves.is_empty():
				side = -side
				continue
			var pick: Dictionary = moves[rng.randi_range(0, moves.size() - 1)]
			board = R.apply(board, side, int(pick["cell"]))
			side = -side
		for sd in [R.INK, R.BONE]:
			var moves: Array = R.legal_moves(board, sd)
			if _pairs(moves) != _naive(board, sd):
				mismatches += 1
			var cells: Array = []
			for m in moves:
				cells.append(int(m["cell"]))
				if AI.flips_cells(board, sd, int(m["cell"])) != m["flips"]:
					bit_mismatches += 1
			if AI.legal_cells(board, sd) != cells:
				bit_mismatches += 1
	expect(mismatches == 0, "legal_moves matches the naive scanner on %d random positions x 2 sides (mismatches %d)" % [RANDOM_POSITIONS, mismatches])
	expect(bit_mismatches == 0, "the AI bitboard generator matches rules.gd moves and flips (mismatches %d)" % bit_mismatches)


func _ai_basics() -> void:
	var b: Array = R.start()
	var cell := AI.choose(b, R.INK, 0, null)
	expect(cell in [19, 26, 37, 44], "Iris opens with a legal move")
	expect(AI.choose(_board({}), R.INK, 1, null) == -1, "no discs: choose returns -1")
	expect(AI.choose(_board({0: R.INK}), R.BONE, 2, null) == -1, "no Bone discs: Bone has no move, choose returns -1")
	var corner := _board({1: R.BONE, 2: R.INK})
	expect(AI.choose(corner, R.INK, 2, null) == 0, "Odile takes the corner when it is the only good move")
	expect(AI.best_move_reason(corner, R.INK, 0) == "It takes a corner.", "reason names a corner")
	expect(AI.best_move_reason(b, R.INK, 19) == "It leaves your opponent the fewest moves.", "opening reason is the mobility one (got %s)" % AI.best_move_reason(b, R.INK, 19))
	expect(AI.best_move_reason(b, R.INK, 63) == AI.FALLBACK_REASON, "an illegal cell gets the fallback sentence")
	var edge := _board({2: R.INK, 3: R.BONE, 4: R.BONE, 5: R.BONE, 9: R.BONE})
	expect(AI.best_move_reason(edge, R.INK, 6) == "It takes the most discs on an edge.", "edge reason for the edge run")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var first := AI.choose(b, R.INK, 0, rng)
	rng.seed = 7
	expect(AI.choose(b, R.INK, 0, rng) == first, "Iris with the same seed picks the same move")


## Plays one game; returns {"board", "plies", "ok"} and records the slowest move.
func _play(ink_level: int, bone_level: int, game_seed: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = game_seed
	var board: Array = R.start()
	var side: int = R.INK
	var plies := 0
	var ok := true
	while not R.is_over(board):
		if plies >= SIM_PLY_LIMIT:
			ok = false
			break
		var moves: Array = R.legal_moves(board, side)
		var level: int = ink_level if side == R.INK else bone_level
		var started := Time.get_ticks_usec()
		var cell: int = AI.choose(board, side, level, rng)
		var took_ms: int = int((Time.get_ticks_usec() - started) / 1000)
		sim_worst_ms = maxi(sim_worst_ms, took_ms)
		var legal := false
		for m in moves:
			if int(m["cell"]) == cell:
				legal = true
		if not legal:
			ok = false
			break
		board = R.apply(board, side, cell)
		plies += 1
		var next: int = R.next_side(board, side)
		if next == side:
			plies += 1
		side = next
	return {"board": board, "plies": plies, "ok": ok}


func _simulate() -> String:
	# Half the games mix Iris and Marek; the rest are Iris against itself (cheap, still checked).
	var pairs: Array = [[0, 1], [1, 0], [0, 0], [0, 0]]
	var bad := 0
	var longest := 0
	for g in SIM_IRIS_MAREK_GAMES:
		var pair: Array = pairs[g % pairs.size()]
		var res: Dictionary = _play(int(pair[0]), int(pair[1]), 5000 + g)
		var board: Array = res["board"]
		longest = maxi(longest, int(res["plies"]))
		if not bool(res["ok"]) or not R.is_over(board):
			bad += 1
		_check_result(board)
	expect(bad == 0, "all %d Iris/Marek games end within %d plies with legal moves (bad %d)" % [SIM_IRIS_MAREK_GAMES, SIM_PLY_LIMIT, bad])
	# Odile against Iris, colours alternating (Odile's 250 ms budget makes each game slow).
	var odile_wins := 0
	var odile_games := 0
	var odile_bad := 0
	for g in SIM_ODILE_GAMES:
		var opponent := 0
		var odile_is_ink: bool = g % 2 == 0
		var ink_level: int = 2 if odile_is_ink else opponent
		var bone_level: int = opponent if odile_is_ink else 2
		var res2: Dictionary = _play(ink_level, bone_level, 9000 + g)
		var board2: Array = res2["board"]
		longest = maxi(longest, int(res2["plies"]))
		if not bool(res2["ok"]) or not R.is_over(board2):
			odile_bad += 1
		_check_result(board2)
		odile_games += 1
		var odile_side: int = R.INK if odile_is_ink else R.BONE
		if R.winner(board2) == odile_side:
			odile_wins += 1
	expect(odile_bad == 0, "all %d Odile games end within %d plies with legal moves (bad %d)" % [SIM_ODILE_GAMES, SIM_PLY_LIMIT, odile_bad])
	expect(odile_wins >= 7, "Odile beats Iris in at least 7 of 10 alternating-colour games (won %d)" % odile_wins)
	expect(sim_worst_ms < MOVE_BUDGET_MS, "every computer move finishes under %d ms (slowest %d ms)" % [MOVE_BUDGET_MS, sim_worst_ms])
	return "sim iris_marek=%d odile=%d odile_vs_iris_wins=%d/%d longest_ply=%d worst_move_ms=%d" % [SIM_IRIS_MAREK_GAMES, SIM_ODILE_GAMES, odile_wins, odile_games, longest, sim_worst_ms]


func _check_result(board: Array) -> void:
	var ink: int = R.count(board, R.INK)
	var bone: int = R.count(board, R.BONE)
	expect(ink + bone <= 64, "disc counts sum to at most 64")
	var expected: int = signi(ink - bone)
	expect(R.winner(board) == expected, "winner matches the disc counts")


func _run() -> void:
	_start_layout()
	_opening()
	_apply_rules()
	_multi_direction()
	_no_flip_across_gap()
	_edges_and_corners()
	_passes_and_end()
	_random_positions()
	_ai_basics()
	var sim_line := _simulate()
	print(sim_line)
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
