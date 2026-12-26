extends SceneTree
## Whole computer games (DESIGN §Simulation test), shared by the test_sim_*.gd files. Each file plays
## its own part of the same numbered games, so they can run side by side; together they play all
## 200 Iris/Marek games and all 10 Odile games. test_sim_parts.gd checks that no game is left out.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const SIM_IRIS_MAREK_GAMES := 200
const SIM_ODILE_GAMES := 10
const SIM_PLY_LIMIT := 70
const MOVE_BUDGET_MS := 600

var checks: int = 0
var failures: int = 0
var sim_worst_ms: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: simulation watchdog")
		quit(1))
	call_deferred("_run")


## Each file says which games it plays.
func _run() -> void:
	push_error("FAIL: sim_games.gd is a base, not a test")
	quit(1)


func finish(line: String) -> void:
	expect(sim_worst_ms < MOVE_BUDGET_MS, "every computer move finishes under %d ms (slowest %d ms)" % [MOVE_BUDGET_MS, sim_worst_ms])
	print("%s worst_move_ms=%d checks=%d failures=%d" % [line, sim_worst_ms, checks, failures])
	quit(1 if failures > 0 else 0)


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


## Iris/Marek games `from` up to, not including, `to`. Half mix the two; the rest are Iris against
## itself (cheap, still checked).
func iris_marek(from: int, to: int) -> String:
	var pairs: Array = [[0, 1], [1, 0], [0, 0], [0, 0]]
	var bad := 0
	var longest := 0
	for g in range(from, to):
		var pair: Array = pairs[g % pairs.size()]
		var res: Dictionary = _play(int(pair[0]), int(pair[1]), 5000 + g)
		var board: Array = res["board"]
		longest = maxi(longest, int(res["plies"]))
		if not bool(res["ok"]) or not R.is_over(board):
			bad += 1
		_check_result(board)
	expect(to > from and bad == 0, "Iris/Marek games %d to %d end within %d plies with legal moves (bad %d)" % [from, to - 1, SIM_PLY_LIMIT, bad])
	return "sim iris_marek=%d..%d longest_ply=%d" % [from, to - 1, longest]


## Odile against Iris, colours alternating (Odile's 250 ms budget makes each game slow).
func odile() -> String:
	var wins := 0
	var bad := 0
	var longest := 0
	for g in SIM_ODILE_GAMES:
		var odile_is_ink: bool = g % 2 == 0
		var res: Dictionary = _play(2 if odile_is_ink else 0, 0 if odile_is_ink else 2, 9000 + g)
		var board: Array = res["board"]
		longest = maxi(longest, int(res["plies"]))
		if not bool(res["ok"]) or not R.is_over(board):
			bad += 1
		_check_result(board)
		if R.winner(board) == (R.INK if odile_is_ink else R.BONE):
			wins += 1
	expect(bad == 0, "all %d Odile games end within %d plies with legal moves (bad %d)" % [SIM_ODILE_GAMES, SIM_PLY_LIMIT, bad])
	expect(wins >= 7, "Odile beats Iris in at least 7 of 10 alternating-colour games (won %d)" % wins)
	return "sim odile=%d odile_vs_iris_wins=%d longest_ply=%d" % [SIM_ODILE_GAMES, wins, longest]


func _check_result(board: Array) -> void:
	var ink: int = R.count(board, R.INK)
	var bone: int = R.count(board, R.BONE)
	expect(ink + bone <= 64, "disc counts sum to at most 64")
	var expected: int = signi(ink - bone)
	expect(R.winner(board) == expected, "winner matches the disc counts")
