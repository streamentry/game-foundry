extends SceneTree
## Hint reasons (DESIGN §Core loop, "Why?"). Each expected reason is recomputed here from rules.gd
## alone: margins by a plain memoized minimax (no alpha-beta), the other reasons by direct checks
## in the same order. hint_reason.gd must give the same kind and values, and every sentence must
## be true. Prints hint_reason checks=N failures=M and quits 1 on any failure.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const H = preload("res://scripts/hint_reason.gd")

const GAMES := 60
const HINT_LEVEL := 2
const EXACT_MAX_AFTER := 6
## Searches are bounded by count, not by time, so a slow machine checks the same positions.
const EXTRA_GAMES := 40
const DRAW_SEARCH_SEEDS := 600
const TIMING_POSITIONS := 30
const TIMING_LIMIT_MS := 400
const CORNERS: Array = [0, 7, 56, 63]
const KINDS: Array = ["corner", "margin_win", "margin_draw", "margin_loss", "pass", "guard", "fewest", "safe", "edge", "count"]

var checks: int = 0
var failures: int = 0
var seen: Dictionary = {}
var memo: Dictionary = {}
var checked_positions: int = 0
var timing_line: String = ""


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


## Naive minimax from `side`'s view: final disc difference with best play by both, passes allowed.
func _naive(board: Array, side: int) -> int:
	var key := str(side) + "|" + str(board)
	if memo.has(key):
		return int(memo[key])
	var moves: Array = R.legal_moves(board, side)
	var v := 0
	if moves.is_empty():
		if R.legal_moves(board, -side).is_empty():
			v = R.count(board, side) - R.count(board, -side)
		else:
			v = -_naive(board, -side)
	else:
		v = -1000
		for m in moves:
			v = maxi(v, -_naive(R.apply(board, side, int(m["cell"])), -side))
	memo[key] = v
	return v


## Final margin for `side` after it plays `cell` (a legal cell), from the naive minimax.
func _margin(board: Array, side: int, cell: int) -> int:
	return -_naive(R.apply(board, side, cell), -side)


func _corner_reply(board: Array, side: int) -> bool:
	for c in CORNERS:
		if not R.flips_at(board, side, c).is_empty():
			return true
	return false


func _exp(kind: String, args: Array) -> Dictionary:
	return {"kind": kind, "args": args}


## The expected reason, checked in the spec's order, from rules.gd and the naive minimax only.
func _expected(board: Array, side: int, cell: int) -> Dictionary:
	var moves: Array = R.legal_moves(board, side)
	var flips: Array = []
	for m in moves:
		if int(m["cell"]) == cell:
			flips = m["flips"]
	if flips.is_empty():
		return _exp("illegal", [])
	if CORNERS.has(cell):
		return _exp("corner", [])
	var after: Array = R.apply(board, side, cell)
	if R.empties(after) <= EXACT_MAX_AFTER:
		var mine := _margin(board, side, cell)
		var best := mine
		for m in moves:
			best = maxi(best, _margin(board, side, int(m["cell"])))
		if mine == best:
			if mine > 0:
				return _exp("margin_win", [mine])
			if mine == 0:
				return _exp("margin_draw", [])
			return _exp("margin_loss", [-mine])
	if not R.is_over(after) and R.legal_moves(after, -side).is_empty():
		return _exp("pass", [])
	if _corner_reply(board, -side) and not _corner_reply(after, -side):
		return _exp("guard", [])
	var mine_r := 0
	var fewest := 1000000
	var most := -1
	for m in moves:
		var n: int = R.legal_moves(R.apply(board, side, int(m["cell"])), -side).size()
		fewest = mini(fewest, n)
		most = maxi(most, n)
		if int(m["cell"]) == cell:
			mine_r = n
	if mine_r >= 1 and mine_r == fewest and fewest < most:
		if mine_r == 1:
			return _exp("fewest", [])
		return _exp("fewest", [mine_r])
	if not _corner_reply(after, -side):
		for m in moves:
			if int(m["cell"]) != cell and _corner_reply(R.apply(board, side, int(m["cell"])), -side):
				return _exp("safe", [])
	var r: int = cell >> 3
	var c: int = cell & 7
	if r == 0 or r == 7 or c == 0 or c == 7:
		return _exp("edge", [])
	if flips.size() == 1:
		return _exp("count", [])
	return _exp("count", [flips.size()])


func _same_args(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if int(a[i]) != int(b[i]):
			return false
	return true


func _check_cell(board: Array, side: int, cell: int, check_reason: bool) -> void:
	var want := _expected(board, side, cell)
	var got := H.explain(board, side, cell)
	var kind: String = got["kind"]
	expect(kind == want["kind"], "kind at cell %d: got %s, expected %s" % [cell, kind, want["kind"]])
	if kind == "illegal":
		return
	seen[kind] = true
	var args: Array = got["args"]
	var text: String = got["text"]
	expect(text.count("%d") == args.size() and args.size() <= 1, "placeholders match args for %s" % kind)
	expect(_same_args(args, want["args"]), "args for %s at cell %d: got %s, expected %s" % [kind, cell, str(args), str(want["args"])])
	expect(not text.contains("!"), "no exclamation mark in %s" % kind)
	if check_reason:
		var shown := H.reason(board, side, cell)
		expect(shown == (text if args.is_empty() else text % args), "reason() formats %s" % kind)
	if R.empties(R.apply(board, side, cell)) <= EXACT_MAX_AFTER:
		expect(AI.exact_margin(board, side, cell) == _margin(board, side, cell), "exact_margin matches the naive minimax at cell %d" % cell)


## Checks the hinted cell, one or two random legal cells and one illegal cell. Endgame positions
## (margin territory) use fewer cells, since each exact check there costs a few hundred ms.
func _check_position(board: Array, side: int, rng: RandomNumberGenerator, level: int, endgame: bool) -> void:
	checked_positions += 1
	memo.clear()
	var before: Array = board.duplicate(true)
	var moves: Array = R.legal_moves(board, side)
	var legal: Array = []
	for m in moves:
		legal.append(int(m["cell"]))
	var hint: int = AI.choose(board, side, level, rng)
	expect(legal.has(hint), "hinted cell %d is legal" % hint)
	_check_cell(board, side, hint, not endgame)
	var extra := 1 if endgame else 2
	for _i in extra:
		_check_cell(board, side, int(legal[rng.randi_range(0, legal.size() - 1)]), false)
	for cell in 64:
		if not legal.has(cell):
			_check_cell(board, side, cell, false)
			break
	expect(board == before, "board is not mutated by the checks")


## Plays one seeded random game. Positions with more than 8 empties are checked every `every`
## plies. The first position the game can solve is checked once when `endgame_sample` is set.
## Odile's hint (HINT_LEVEL, about 250 ms) is used only at ply 16 of a `deep` game; other checks
## use Iris, which is cheap and still gives a legal cell.
func _play_game(seed_value: int, every: int, deep: bool, endgame_sample: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var board: Array = R.start()
	var side: int = R.INK
	var ply := 0
	var endgame_done := false
	while true:
		var moves: Array = R.legal_moves(board, side)
		var empties: int = R.empties(board)
		if empties > 8 and (ply % every == 0 or (deep and ply == 16)):
			var odile: bool = deep and ply == 16
			_check_position(board, side, rng, HINT_LEVEL if odile else 0, false)
		elif endgame_sample and empties <= EXACT_MAX_AFTER + 1 and not endgame_done:
			endgame_done = true
			_check_position(board, side, rng, 0, true)
		var pick: int = int(moves[rng.randi_range(0, moves.size() - 1)]["cell"])
		board = R.apply(board, side, pick)
		var nxt: int = R.next_side(board, side)
		if nxt == 0:
			break
		side = nxt
		ply += 1


func _missing_kinds() -> bool:
	for k in KINDS:
		if not seen.has(k):
			return true
	return false


## A random position with exactly `target` empties and the side to move, or [] when none.
func _position_with_empties(seed_value: int, target: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var board: Array = R.start()
	var side: int = R.INK
	while true:
		if R.empties(board) == target:
			return [board, side]
		var moves: Array = R.legal_moves(board, side)
		if moves.is_empty():
			return []
		var pick: int = int(moves[rng.randi_range(0, moves.size() - 1)]["cell"])
		board = R.apply(board, side, pick)
		var nxt: int = R.next_side(board, side)
		if nxt == 0:
			return []
		side = nxt
	return []


## Times AI.exact_margin over every root move of random positions. Seven empties is the
## largest the game solves (6 after the move); its worst case is asserted.
func _timing_for(target: int) -> float:
	var worst_ms := 0.0
	var found := 0
	var seed_value := 9000 + target * 1000
	while found < TIMING_POSITIONS and seed_value < 9000 + target * 1000 + 400:
		var found_pos: Array = _position_with_empties(seed_value, target)
		seed_value += 1
		if found_pos.is_empty():
			continue
		var board: Array = found_pos[0]
		var side: int = found_pos[1]
		var t0 := Time.get_ticks_usec()
		for m in R.legal_moves(board, side):
			AI.exact_margin(board, side, int(m["cell"]))
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		worst_ms = maxf(worst_ms, ms)
		found += 1
	expect(found == TIMING_POSITIONS, "found %d positions with %d empties" % [found, target])
	timing_line += " empties=%d worst_ms=%.1f n=%d" % [target, worst_ms, found]
	return worst_ms


func _timing() -> void:
	var worst := _timing_for(EXACT_MAX_AFTER + 1)
	expect(worst < TIMING_LIMIT_MS, "the exact margins stay under %d ms (worst %.1f)" % [TIMING_LIMIT_MS, worst])
	print("exact_margin all root moves:" + timing_line)


## Searches random late positions for one whose best exact margin is a draw, and checks the cell
## that reaches it. Drawn finishes are rare in random play, so this keeps the draw sentence covered.
func _draw_search(seeds: int) -> void:
	var seed_value := 20000
	while not seen.has("margin_draw") and seed_value < 20000 + seeds:
		seed_value += 1
		for target in [5, 6, 7]:
			var found_pos: Array = _position_with_empties(seed_value, target)
			if found_pos.is_empty():
				continue
			var board: Array = found_pos[0]
			var side: int = found_pos[1]
			var best := -1000
			var best_cell := -1
			for m in R.legal_moves(board, side):
				var cell := int(m["cell"])
				var v := AI.exact_margin(board, side, cell)
				if v > best:
					best = v
					best_cell = cell
			if best == 0:
				memo.clear()
				_check_cell(board, side, best_cell, true)


func _run() -> void:
	var started := Time.get_ticks_msec()
	for g in GAMES:
		var sampled: bool = g % 5 == 0
		_play_game(1000 + g, 6, sampled, sampled)
	var search_seed := 5000
	while _missing_kinds() and search_seed < 5000 + EXTRA_GAMES:
		_play_game(search_seed, 6, false, true)
		search_seed += 1
	if not seen.has("margin_draw"):
		_draw_search(DRAW_SEARCH_SEEDS)
	for k in KINDS:
		expect(seen.has(k), "kind %s appears in at least one checked position" % k)
	print("positions=%d kinds_seen=%s search_games=%d" % [checked_positions, str(seen.keys()), search_seed - 5000])
	_timing()
	print("seconds=%.1f" % (float(Time.get_ticks_msec() - started) / 1000.0))
	print("hint_reason checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
