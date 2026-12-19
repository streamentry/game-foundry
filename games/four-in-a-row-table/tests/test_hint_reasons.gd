extends SceneTree
## Hint reasons: every "why" sentence is true for its position, at most 18 words, free of
## exclamation marks, and never the old generic fallback. Checks hand-built positions for
## each category and about 2000 seeded random positions.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const TARGET_POSITIONS := 2000
const MAX_SEED := 4000
const MAX_WORDS := 18
const OLD_FALLBACK := "keeps you near the middle and gives no quick win away"
var checks := 0
var failures := 0
var counts := {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func play(number: int, cols: Array) -> Dictionary:
	var st := R.new_game(number)
	for c in cols:
		st = R.drop(st, c)
	return st


func _initialize() -> void:
	_hand_built()
	var made := _random_positions()
	expect(made >= 1000, "at least 1000 random positions were checked (got %d)" % made)
	print("hint_reason counts: %s" % str(counts))
	print("hint_reasons positions=%d" % made)
	print("hint_reasons checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ── hand-built positions, one per category ──────────────────────────────────────────

func _hand_built() -> void:
	# Player 1 wins in column 3 on the bottom row.
	var win_now := play(1, [0, 0, 1, 1, 2, 2])
	_exact(win_now, 3, "win", "hand: win in one")
	# Player 2 threatens column 3; player 1 must block there.
	var block_now := play(1, [6, 0, 6, 1, 4, 2])
	_exact(block_now, 3, "block", "hand: block a loss in one")
	# Player 1 holds bottom 1 and 2; column 3 makes three with both ends (0 and 4) open.
	var double_now := play(1, [1, 6, 2, 6])
	_exact(double_now, 3, "double", "hand: two places to win at once")
	# Player 2 holds row 2 over columns 3-5. Dropping at column 2 lets player 2 win above.
	var avoid_now := play(1, [3, 3, 5, 5, 0, 4, 0, 4])
	var h := AI.hint(avoid_now)
	var reason := AI.hint_reason(avoid_now, h["col"])
	expect(reason["key"] == "avoid" and String(h["why"]).contains("third column from the left"), "hand: avoid names the column that lets them win: %s" % h["why"])
	_check(avoid_now, h["col"], reason, h["why"], "hand avoid")


func _exact(st: Dictionary, col: int, key: String, label: String) -> void:
	var h := AI.hint(st)
	expect(h["col"] == col, "%s: hint column is %d, expected %d" % [label, h["col"], col])
	var reason := AI.hint_reason(st, h["col"])
	expect(reason["key"] == key, "%s: category is %s, expected %s (%s)" % [label, reason["key"], key, h["why"]])
	_check(st, h["col"], reason, h["why"], label)


# ── seeded random positions ─────────────────────────────────────────────────────────

func _random_positions() -> int:
	var made := 0
	for seed_n in range(1, MAX_SEED + 1):
		if made >= TARGET_POSITIONS:
			break
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		var k := rng.randi_range(0, 30)
		var st := R.new_game(seed_n)
		for _i in k:
			var legal := R.legal_cols(st)
			st = R.drop(st, legal[rng.randi_range(0, legal.size() - 1)])
			if st["over"]:
				break
		if st["over"]:
			continue
		made += 1
		var h := AI.hint(st)
		var col: int = h["col"]
		expect(col == AI.best_col(st, 6), "seed %d: hint column matches the search" % seed_n)
		var reason := AI.hint_reason(st, col)
		_check(st, col, reason, h["why"], "seed %d" % seed_n)
	return made


# ── truth checks, recomputed from the rules ─────────────────────────────────────────

func _check(st: Dictionary, col: int, reason: Dictionary, why: String, label: String) -> void:
	var me: int = st["turn"]
	var other := R.other(me)
	var after := R.drop(st, col)
	var gives_win := col in R.winning_cols(after, other)
	var key: String = reason["key"]
	var args: Array = reason["args"]
	counts[key] = counts.get(key, 0) + 1
	expect(why == AI.REASONS[key] % args, "%s: text is the %s template" % [label, key])
	expect(args[0] == R.phrase(col), "%s: the first column phrase names the hinted column" % label)
	var words := why.split(" ", false).size()
	expect(words <= MAX_WORDS, "%s: %d words, over %d: %s" % [label, words, MAX_WORDS, why])
	expect(not why.contains("!"), "%s: no exclamation mark: %s" % [label, why])
	expect(not why.contains(OLD_FALLBACK), "%s: no old generic fallback: %s" % [label, why])
	match key:
		"win":
			expect(col in R.winning_cols(st, me), "%s: win reason, but %d does not complete four" % [label, col])
		"block":
			expect(col in R.winning_cols(st, other), "%s: block reason, but the opponent has no four at %d" % [label, col])
		"double":
			var mine := R.copy(after)
			mine["turn"] = me
			expect(R.winning_cols(mine, me).size() >= 2, "%s: double reason, but fewer than two winning columns" % label)
		"avoid":
			expect(not gives_win, "%s: avoid reason, but the hinted column itself gives the win" % label)
			expect(_avoid_holds(st, col, args[1]), "%s: avoid reason names a column that does not let the other player win above: %s" % [label, args[1]])
		"line":
			var run := _run_through(after["grid"], R.landing_row(st["grid"], col), col, me)
			expect(run >= 3 and run < 4 and run == args[1], "%s: line reason, but the longest run is %d" % [label, run])
		"lost":
			expect(gives_win, "%s: lost reason, but the column does not let the other player win" % label)
		"middle":
			expect(col in [2, 3, 4] and not gives_win, "%s: middle reason for column %d that is an edge or gives a win" % [label, col])
		"safe":
			expect(not gives_win and not (col in [2, 3, 4]), "%s: safe reason, but the column is central or gives a win" % label)
		_:
			expect(false, "%s: unknown reason key %s" % [label, key])


## True when some column whose phrase is `phrase` is not `col` and lets the other player win on the next move there.
func _avoid_holds(st: Dictionary, col: int, phrase: String) -> bool:
	var other := R.other(st["turn"])
	for x in 7:
		if x == col or R.phrase(x) != phrase or not R.can_drop(st, x):
			continue
		var a := R.drop(st, x)
		if not a["over"] and x in R.winning_cols(a, other):
			return true
	return false


## Longest run of `p` through (r, c) after the disc lands there, counted by the test itself.
func _run_through(grid: Array, r: int, c: int, p: int) -> int:
	var best := 1
	for d in [[0, 1], [1, 0], [1, 1], [1, -1]]:
		var n := 1
		for s in [1, -1]:
			var rr: int = r + d[0] * s
			var cc: int = c + d[1] * s
			while rr >= 0 and rr < R.ROWS and cc >= 0 and cc < R.COLS and grid[rr * R.COLS + cc] == p:
				n += 1
				rr += d[0] * s
				cc += d[1] * s
		best = maxi(best, n)
	return best
