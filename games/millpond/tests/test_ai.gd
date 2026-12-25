extends SceneTree
## The computer: it only ever plays legal steps, the same position and seed give the same
## answer, each level is stronger than the one below, the gentle level errs like a person
## and not at random, the search stays inside its budget, and a hint's reason is true.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
var checks := 0
var failures := 0
var search := AI.Search.new()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_tactics()
	_same_answer()
	_gentle_is_human()
	_hints_are_true()
	_self_play()
	_strength()
	print("ai checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _pos(mine: Array, theirs: Array, turn: int = 0, hand: Array = [0, 0], fly: bool = true) -> Dictionary:
	var board: Array = []
	board.resize(R.N)
	board.fill(0)
	for p in mine:
		board[p] = 1
	for p in theirs:
		board[p] = 2
	return R.position(board, turn, hand, fly)


func _rng(seed_no: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	return rng


func _tactics() -> void:
	# Side 1 to place: 8 and 9 are its own, 10 closes the mill. You threaten 2.
	var st := _pos([0, 1, 20], [8, 9, 22], 1, [6, 6])
	for level in ["steady", "sharp"]:
		var c := AI.choose(st, level, _rng(1), search)
		expect(c["steps"][0] == R.place_code(10) and c["steps"].size() == 2, "%s closes its mill and takes a stone: %s" % [level, c["steps"]])
		expect(R.to(c["steps"][1]) in [0, 1], "%s takes one of the two stones that threaten a mill: %s" % [level, c["steps"]])
	# No mill of its own: it must stop yours on 2.
	var block := _pos([0, 1, 20], [4], 1, [8, 6])
	for level in ["steady", "sharp"]:
		expect(AI.choose(block, level, _rng(1), search)["steps"] == [R.place_code(2)], "%s blocks a mill" % level)
	# With a mill already closed, the answer is just the take.
	var taking := R.play(_pos([0, 1, 20], [8, 9, 22], 1, [6, 6]), R.place_code(10))
	for level in AI.LEVELS:
		var c := AI.choose(taking, level, _rng(2), search)
		expect(c["steps"].size() == 1 and R.kind(c["steps"][0]) == "take" and R.is_legal(taking, c["steps"][0]), "%s finishes a mill someone else began: %s" % [level, c["steps"]])
	# A win in one is taken: they have three, the mill takes one.
	var win := _pos([0, 1, 3, 20, 13], [8, 12, 22], 0)
	var w := AI.choose(win, "sharp", _rng(1), search)
	var after := R.play(R.play(win, w["steps"][0]), w["steps"][1] if w["steps"].size() > 1 else -1)
	expect(R.is_over(after) and R.winner(after) == 0, "the sharp level wins when it can: %s" % [w["steps"]])
	# A side with nothing to do gets no steps.
	var done := R.play(R.play(win, w["steps"][0]), w["steps"][1])
	expect(AI.choose(done, "sharp", _rng(1), search)["steps"].is_empty(), "a finished game has no answer")


func _same_answer() -> void:
	var st := R.new_game(0, true)
	var rng := _rng(77)
	for i in 14:
		var c := AI.choose(st, "steady", rng, search)
		for code in c["steps"]:
			st = R.play(st, code)
	for level in AI.LEVELS:
		var a: Array = AI.choose(st, level, _rng(5), search)["steps"]
		var b: Array = AI.choose(st, level, _rng(5), AI.Search.new())["steps"]
		expect(a == b, "%s: the same position and seed give the same answer" % level)
	var s1: Dictionary = AI.choose(st, "sharp", _rng(1), search)
	var s2: Dictionary = AI.choose(st, "sharp", _rng(999), search)
	expect(s1["steps"] == s2["steps"], "the sharp level does not depend on the seed")
	expect(s1["nodes"] <= AI.SHARP_NODES + 1 and s1["depth"] >= 3, "the sharp level stays inside its budget and looks at least three turns ahead (%d positions, depth %d)" % [s1["nodes"], s1["depth"]])
	var started := Time.get_ticks_msec()
	AI.choose(st, "sharp", _rng(1), search)
	var took := Time.get_ticks_msec() - started
	expect(took < AI.TIME_CAP_MS + 500, "one sharp answer takes %d ms here" % took)
	print("sharp: %d positions, depth %d, %d ms" % [s1["nodes"], s1["depth"], took])
	# A search that is told to stop gives up at once.
	search.cancel = true
	var stopped: Dictionary = AI.choose(st, "sharp", _rng(1), search)
	search.cancel = false
	expect(stopped["nodes"] <= 2 and R.is_legal(st, stopped["steps"][0]), "a cancelled search stops and still names a legal step")


## The gentle level takes most mills, misses some of yours, and never plays an illegal or
## pointless step: with a mill on offer and nothing else, it closes it nearly always.
func _gentle_is_human() -> void:
	var own := _pos([0, 1, 20], [8, 9, 22], 1, [6, 6])
	var yours := _pos([0, 1, 20], [4], 1, [8, 6])
	var took := 0
	var blocked := 0
	for i in 200:
		if AI.choose(own, "gentle", _rng(i), search)["steps"][0] == R.place_code(10):
			took += 1
		if AI.choose(yours, "gentle", _rng(i), search)["steps"][0] == R.place_code(2):
			blocked += 1
	expect(took >= 160 and took < 200, "gentle closes its own mill most of the time, not always (%d of 200)" % took)
	expect(blocked >= 90 and blocked <= 160, "gentle sees your mill more often than not, and misses some (%d of 200)" % blocked)
	print("gentle: closed %d of 200 mills, blocked %d of 200" % [took, blocked])


func _hints_are_true() -> void:
	var rng := _rng(12)
	var kinds := {}
	for game in 6:
		var st := R.new_game(game % 2, true)
		var guard := 0
		while not R.is_over(st) and guard < 120:
			guard += 1
			var h := AI.hint(st, search)
			var first: int = h["steps"][0]
			var side: int = st["turn"]
			expect(R.is_legal(st, first), "a hint is a legal step")
			kinds[h["kind"]] = int(kinds.get(h["kind"], 0)) + 1
			match h["kind"]:
				"mill":
					expect(R.closes_mill(st["board"], side, R.from(first), R.to(first)), "a hint that says mill closes one")
				"block":
					var other := st.duplicate(true)
					other["turn"] = 1 - side
					var could := false
					for code in R.steps(other):
						if R.to(code) == R.to(first) and R.closes_mill(st["board"], 1 - side, R.from(code), R.to(code)):
							could = true
					expect(could, "a hint that says block stops a mill they could close")
				"pair":
					var next := R.play(st, first)
					var found := false
					for line in R.lines_at(R.to(first)):
						var mine := 0
						var empty := 0
						for q in line:
							mine += 1 if next["board"][q] == side + 1 else 0
							empty += 1 if next["board"][q] == 0 else 0
						found = found or (mine == 2 and empty == 1)
					expect(found, "a hint that says pair leaves two on a line with the third point empty")
				"take_pair":
					expect(R.kind(first) == "take" and AI.pairs_through(st["board"], 1 - side, R.to(first)) > 0, "a hint that says it breaks a pair does")
				"take":
					expect(R.kind(first) == "take", "a take hint is a take")
			# Play on with the steady level so positions vary.
			var c := AI.choose(st, "steady", rng, search)
			for code in c["steps"]:
				st = R.play(st, code)
	expect(kinds.has("mill") and kinds.has("block") and kinds.has("pair"), "the usual reasons all come up: %s" % kinds)
	print("hint reasons: %s" % kinds)


## Every level against every level: thousands of steps, none illegal, every game ends.
func _self_play() -> void:
	var plies := 0
	var rng := _rng(31)
	var pairs := [["gentle", "gentle"], ["gentle", "steady"], ["steady", "steady"], ["steady", "gentle"]]
	for game in 60:
		var pair: Array = pairs[game % pairs.size()]
		var st := R.new_game(game % 2, game % 5 != 0)
		var guard := 0
		while not R.is_over(st) and guard < 600:
			guard += 1
			var c := AI.choose(st, pair[st["turn"]], rng, search)
			expect(not c["steps"].is_empty(), "a side to move always gets an answer")
			for code in c["steps"]:
				var next := R.play(st, code)
				expect(next != st, "%s chose a legal step (%d)" % [pair[st["turn"]], code])
				st = next
				plies += 1
		expect(R.is_over(st), "game %d ends" % game)
	expect(plies >= 3000, "at least three thousand steps were played (%d)" % plies)
	print("self-play: %d steps" % plies)


func _match(a: String, b: String, games: int, nodes: int) -> Array:
	var score := [0, 0, 0]
	var rng := _rng(8)
	for game in games:
		var levels := [a, b] if game % 2 == 0 else [b, a]
		var st := R.new_game(0, true)
		while not R.is_over(st):
			var level: String = levels[st["turn"]]
			var c: Dictionary
			if level == "sharp":
				search.load_state(st)
				c = AI._deepen(search, st, AI._root(search, st), nodes)
			else:
				c = AI.choose(st, level, rng, search)
			for code in c["steps"]:
				var next := R.play(st, code)
				expect(next != st, "%s chose a legal step" % level)
				st = next
		var w := R.winner(st)
		if w < 0:
			score[2] += 1
		else:
			score[0 if levels[w] == a else 1] += 1
	return score


func _strength() -> void:
	var low := _match("steady", "gentle", 20, 0)
	expect(low[0] >= 15, "steady beats gentle in most games: %s" % [low])
	# A fifth of the real budget keeps this test short; the full budget is stronger still.
	var high := _match("sharp", "steady", 12, AI.SHARP_NODES / 5)
	expect(high[0] > high[1] and high[0] >= 6, "sharp beats steady more often than it loses: %s" % [high])
	print("steady v gentle %s, sharp v steady %s (wins, losses, draws)" % [low, high])
