extends SceneTree
## The computer (scripts/ai.gd): legal answers, same answer twice, tactics, eyes kept, dead
## stones on hand-made boards, cancel, and the gentle level's strength. Games run on threads.
## Prints one final line: checks=N failures=M. Exit 1 on any failure.
## Sharp-vs-steady matches and hint kinds are in test_ai_b.gd.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const THREADS := 8
const SHARP_TEST_PLAYOUTS := 40

var checks := 0
var failures := 0


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	test_legal_and_repeatable()
	test_hanging_group()
	test_saves_own_group()
	test_keeps_eyes()
	test_dead_stones()
	test_cancel_is_fast()
	test_gentle_strength()
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func _rng(seed_no: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	return rng


func _pos(black: Array, white: Array, turn: int = 0) -> Dictionary:
	return R.from_position(black, white, turn)


# ---------------------------------------------------------------- games on threads

func _pick(level: String, st: Dictionary, rng: RandomNumberGenerator, search: AI.Search) -> int:
	if level == "trivial":
		return _trivial(st, rng)
	return AI.choose(st, level, rng, search, SHARP_TEST_PLAYOUTS)


## One game between two levels. Colours alternate: even games level a is black.
## Returns {"winner_level", "moves", "ended", "early_pass", "illegal", "unowned"}.
func _play_game(a: String, b: String, g: int) -> Dictionary:
	var black_level := a if g % 2 == 0 else b
	var white_level := b if g % 2 == 0 else a
	var search := AI.Search.new()
	var rng := _rng(1000 + g)
	var st := R.new_game(0)
	var moves := 0
	var early_pass := false
	var illegal := 0
	while moves < 200 and not st["counting"]:
		var level: String = black_level if int(st["turn"]) == 0 else white_level
		var p := _pick(level, st, rng, search)
		if p == R.PASS and moves < 20:
			early_pass = true
		var nxt: Dictionary = R.play(st, p)
		if is_same(nxt, st):
			illegal += 1
			break
		st = nxt
		moves += 1
	var dead: Array = AI.estimate_dead(st, g, 60)
	var result: Dictionary = R.count(st["board"], dead, 0)
	var winner_level := black_level if int(result["winner"]) == 0 else white_level
	return {"winner_level": winner_level, "moves": moves, "ended": bool(st["counting"]), "early_pass": early_pass, "illegal": illegal,
		"unowned": (result["owner"] as Array).count(0)}


func _games_worker(job: Array) -> Array:
	var out := []
	for g in range(int(job[3]), int(job[3]) + int(job[4])):
		out.append(_play_game(String(job[0]), String(job[1]), g))
	return out


## Plays games on THREADS threads. Each game is deterministic from its number.
func _run_games(a: String, b: String, games: int) -> Array:
	var per := int(ceil(float(games) / float(THREADS)))
	var threads := []
	for t in THREADS:
		var first := t * per
		var count := mini(per, games - first)
		if count <= 0:
			continue
		var th := Thread.new()
		th.start(_games_worker.bind([a, b, 0, first, count]))
		threads.append(th)
	var out := []
	for th in threads:
		out.append_array(th.wait_to_finish())
	return out


func _check_games(results: Array, label: String) -> void:
	var illegal := 0
	var unended := 0
	var early := 0
	var longest := 0
	var unowned := 0
	for r in results:
		unowned = maxi(unowned, int(r["unowned"]))
		illegal += int(r["illegal"])
		unended += 0 if bool(r["ended"]) else 1
		early += 1 if bool(r["early_pass"]) else 0
		longest = maxi(longest, int(r["moves"]))
	expect(illegal == 0, "%s: every move is legal (%d illegal)" % [label, illegal])
	expect(unended == 0, "%s: every game ends by two passes (%d not ended)" % [label, unended])
	expect(early == 0, "%s: nobody passes in the first 20 moves (%d games did)" % [label, early])
	expect(longest < 200, "%s: every game ends before 200 moves (longest %d)" % [label, longest])
	expect(unowned <= 6, "%s: nobody ends a game with open ground left (%d unowned points)" % [label, unowned])
	print("%s: longest game %d moves" % [label, longest])


func _wins(results: Array, level: String) -> int:
	var n := 0
	for r in results:
		n += 1 if String(r["winner_level"]) == level else 0
	return n


# ---------------------------------------------------------------- checks

func test_legal_and_repeatable() -> void:
	var results := _run_games("steady", "gentle", 8)
	_check_games(results, "steady v gentle")
	var first := _play_game("steady", "gentle", 5)
	var again := _play_game("steady", "gentle", 5)
	expect(first == again, "the same game number gives the same game")
	var st := R.new_game(2)
	var s1 := AI.choose(st, "steady", _rng(4), AI.Search.new())
	var s2 := AI.choose(st, "steady", _rng(4), AI.Search.new())
	expect(s1 == s2, "steady: same position and seed give the same answer")
	var c1 := AI.choose(st, "sharp", _rng(1), AI.Search.new(), 30)
	var c2 := AI.choose(st, "sharp", _rng(9), AI.Search.new(), 30)
	expect(c1 == c2 and R.why_not(st, c1) == "", "sharp: same position gives the same legal answer (%d)" % c1)
	var h1 := AI.estimate_dead(st, 7, 20)
	var h2 := AI.estimate_dead(st, 7, 20)
	expect(h1 == h2, "estimate_dead: same seed, same answer")


func test_hanging_group() -> void:
	# White 38-41 in row 4 with one breath, at 37. Black to move.
	var st := _pos([29, 30, 31, 32, 42, 47, 48, 49, 50], [38, 39, 40, 41])
	expect(AI.choose(st, "steady", _rng(1), AI.Search.new()) == 37, "steady takes a hanging group of four")
	for seed_no in 3:
		expect(AI.choose(st, "sharp", _rng(seed_no), AI.Search.new(), SHARP_TEST_PLAYOUTS) == 37, "sharp takes a hanging group of four (seed %d)" % seed_no)
	expect(AI.choose(st, "sharp", _rng(1), AI.Search.new()) == 37, "sharp at full playouts takes a hanging group of four")
	var takes := 0
	for seed_no in 200:
		if AI.choose(st, "gentle", _rng(seed_no), AI.Search.new()) == 37:
			takes += 1
	expect(takes >= 100 and takes <= 150, "gentle takes it about six times in ten (%d of 200)" % takes)
	print("gentle takes the hanging group %d of 200" % takes)


func test_saves_own_group() -> void:
	# Black 39-41 in row 4 with one breath at 38. Playing 38 gives it three.
	var st := _pos([39, 40, 41], [30, 31, 32, 42, 48, 49, 50])
	for level in ["steady", "sharp"]:
		var p := AI.choose(st, level, _rng(1), AI.Search.new(), SHARP_TEST_PLAYOUTS)
		var after: Dictionary = R.play(st, p)
		var breaths: int = (R.group(after["board"], 39)["breaths"] as Array).size()
		expect(p == 38 and breaths >= 2, "%s saves its own group in its last breath (chose %d, %d breaths)" % [level, p, breaths])


func test_keeps_eyes() -> void:
	# Black corner group with two single-point eyes at 1 and 3. White far away.
	var st := _pos([0, 2, 4, 9, 10, 11, 12], [40, 41, 49])
	var filled := 0
	for seed_no in 60:
		var p := AI.choose(st, "gentle", _rng(seed_no), AI.Search.new())
		filled += 1 if p == 1 or p == 3 else 0
	expect(filled == 0, "gentle never fills its own eye (%d times)" % filled)
	for level in ["steady", "sharp"]:
		var p2 := AI.choose(st, level, _rng(2), AI.Search.new(), SHARP_TEST_PLAYOUTS)
		expect(p2 != 1 and p2 != 3, "%s never fills its own eye (chose %d)" % [level, p2])


func test_dead_stones() -> void:
	# Black wall with two real eyes (regions 10,11,19,20 and 13,14,22,23). White 11 is dead in one.
	var wall := [0, 1, 2, 3, 4, 5, 6, 9, 15, 18, 24, 27, 28, 29, 30, 31, 32, 33, 12, 21]
	var wall_dead := AI.estimate_dead(_pos(wall, [11]), 3)
	expect(wall_dead == [11], "a dead stone inside a two-eyed area is named (got %s)" % [wall_dead])
	var wall_alive := AI.estimate_dead(_pos(wall, []), 3)
	expect(wall_alive.is_empty(), "a two-eyed black group is not named (got %s)" % [wall_alive])
	var corner := [0, 2, 4, 9, 10, 11, 12]
	var white_corner := [80, 78, 76, 71, 70, 69, 68]
	expect(AI.estimate_dead(_pos(corner, white_corner), 4).is_empty(), "two living corner groups: nothing is named")
	expect(AI.estimate_dead(_pos(corner, []), 5).is_empty(), "a living corner group is not named")
	var pair := AI.estimate_dead(_pos(wall, [10, 11]), 6)
	expect(pair == [10, 11] or pair == [11, 10], "a whole dead group with one eye is named (got %s)" % [pair])
	expect(AI.estimate_dead(_pos([], []), 7).is_empty(), "an empty board names nothing")
	expect(AI.estimate_dead(_pos([40], []), 8).is_empty(), "a lone stone in the open is not named")


func test_cancel_is_fast() -> void:
	var st := _pos([0, 2, 4, 9, 10, 11, 12], [40, 41, 49])
	var search := AI.Search.new()
	search.cancel = true
	var started := Time.get_ticks_usec()
	var p := AI.choose(st, "sharp", _rng(1), search)
	var ms := (Time.get_ticks_usec() - started) / 1000.0
	expect(ms < 50.0 and R.why_not(st, p) == "", "a cancelled sharp search returns a legal move in %.1f ms" % ms)
	expect(search.playouts_done == 0, "a cancelled search runs no playouts")


## Gentle must lose to steady in at least 85 of 100 games, and a trivial fixed player
## must beat gentle in at least half of 30 games.
func test_gentle_strength() -> void:
	var results := _run_games("steady", "gentle", 100)
	var steady_won := _wins(results, "steady")
	print("steady beat gentle %d of %d games" % [steady_won, results.size()])
	expect(results.size() == 100 and steady_won >= 85, "steady beats gentle at least 85 of 100 (%d)" % steady_won)
	var trivial := _run_games("trivial", "gentle", 30)
	var trivial_won := _wins(trivial, "trivial")
	print("trivial beat gentle %d of %d games" % [trivial_won, trivial.size()])
	expect(trivial_won >= 15, "a trivial fixed player beats gentle in at least half (%d of 30)" % trivial_won)


# ---------------------------------------------------------------- the trivial player

## Takes any capture, saves a stone in its last breath, plays next to the last stone, else a
## random point that is not its own eye. Written only for the test.
func _trivial(st: Dictionary, rng: RandomNumberGenerator) -> int:
	var legal: Array = R.legal_moves(st)
	if legal.is_empty():
		return R.PASS
	var own: int = int(st["turn"]) + 1
	var board: Array = st["board"]
	for p in legal:
		if (R.preview(st, p)["takes"] as Array).size() > 0:
			return p
	for p in legal:
		var pv: Dictionary = R.preview(st, p)
		if (pv["breaths"] as Array).size() < 2:
			continue
		for n in R.neighbours(p):
			if board[n] == own and (R.group(board, n)["breaths"] as Array).size() == 1:
				return p
	var last := R.last_point(st)
	if last >= 0:
		var near := []
		for n in R.neighbours(last):
			if legal.has(n):
				near.append(n)
		if not near.is_empty():
			return near[rng.randi_range(0, near.size() - 1)]
	var sensible := []
	for p in legal:
		var eye := true
		for n in R.neighbours(p):
			eye = eye and board[n] == own
		if not eye:
			sensible.append(p)
	return R.PASS if sensible.is_empty() else sensible[rng.randi_range(0, sensible.size() - 1)]
