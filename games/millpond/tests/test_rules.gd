extends SceneTree
## Every rule in DESIGN.md › Rules as built. Written before rules.gd.
## Points: ring * 8 + spot. Ring 0 is the outer square, 2 the inner. Spots run clockwise from
## the top left corner: 0 TL, 1 top, 2 TR, 3 right, 4 BR, 5 bottom, 6 BL, 7 left.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_geometry()
	_placing()
	_mill_and_take()
	_protection()
	_double_mill()
	_moving()
	_flying()
	_losing()
	_draws()
	_replay()
	_random_games()
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## A board from lists of points.
func _pos(mine: Array, theirs: Array, turn: int = 0, hand: Array = [0, 0], fly: bool = true) -> Dictionary:
	var board: Array = []
	board.resize(R.N)
	board.fill(0)
	for p in mine:
		board[p] = 1
	for p in theirs:
		board[p] = 2
	return R.position(board, turn, hand, fly)


func _geometry() -> void:
	var links := 0
	var degree := {2: 0, 3: 0, 4: 0}
	for p in R.N:
		var near: Array = R.adjacent(p)
		links += near.size()
		degree[near.size()] = int(degree.get(near.size(), 0)) + 1
		for q in near:
			expect(p in R.adjacent(q), "%d and %d are neighbours both ways" % [p, q])
		expect(R.lines_at(p).size() == 2, "point %d lies on two lines" % p)
	expect(links == 64, "32 links (%d ends)" % links)
	expect(degree == {2: 12, 3: 8, 4: 4}, "12 corners, 8 outer and inner middles, 4 crossings: %s" % degree)
	expect(R.lines().size() == 16, "16 lines")
	for line in R.lines():
		expect(line.size() == 3 and line[1] in R.adjacent(line[0]) and line[2] in R.adjacent(line[1]), "a line is three linked points: %s" % [line])
	expect(R.adjacent(0) == [1, 7] or R.adjacent(0) == [7, 1], "the outer top left corner touches the two outer middles")
	expect(9 in R.adjacent(1) and 17 in R.adjacent(9), "the top middles are joined across the rings")
	expect(not 8 in R.adjacent(0), "corners are not joined across the rings")


func _placing() -> void:
	var st := R.new_game(0, true)
	expect(st["turn"] == 0 and st["hand"] == [9, 9] and R.phase(st, 0) == "place", "nine stones each, the chosen side starts")
	expect(R.steps(st).size() == 24, "any empty point may be placed on")
	var next := R.play(st, R.place_code(0))
	expect(st["board"][0] == 0 and st["log"].is_empty(), "play returns a new state")
	expect(next["board"][0] == 1 and next["turn"] == 1 and next["hand"] == [8, 9], "a placed stone ends the turn")
	expect(R.play(next, R.place_code(0)) == next, "an occupied point is refused")
	expect(R.play(next, R.move_code(0, 1)) == next, "no moving while placing")
	expect(R.play(next, R.take_code(0)) == next, "no taking without a mill")
	expect(R.play(next, -5) == next and R.play(next, 99999) == next, "nonsense is refused")
	expect(R.new_game(1, true)["turn"] == 1, "either side may start")


func _mill_and_take() -> void:
	# You: 0, 1 then 2 closes the top outer line. They: 8, 12.
	var st := R.replay(0, true, [R.place_code(0), R.place_code(8), R.place_code(1), R.place_code(12)])
	expect(R.closes_mill(st["board"], 0, -1, 2), "the third stone on a line closes a mill")
	expect(not R.closes_mill(st["board"], 0, -1, 3), "two stones and a corner are no mill")
	st = R.play(st, R.place_code(2))
	expect(st["taking"] and st["turn"] == 0, "a mill keeps the turn until a stone is taken")
	expect(R.steps(st).size() == 2 and R.take_code(8) in R.steps(st), "the only steps are taking their stones")
	expect(R.play(st, R.place_code(5)) == st, "you must take before anything else")
	expect(R.play(st, R.take_code(0)) == st and R.play(st, R.take_code(20)) == st, "you cannot take your own stone or an empty point")
	var after := R.play(st, R.take_code(8))
	expect(after["board"][8] == 0 and not after["taking"] and after["turn"] == 1, "the taken stone leaves and the turn passes")
	expect(after["hand"] == [6, 7], "a taken stone does not come back into the hand")
	expect(R.total(after, 1) == 8 and R.count(after, 1) == 1, "they have eight left, one on the board")
	expect(R.in_mill(after["board"], 0) and R.in_mill(after["board"], 2) and not R.in_mill(after["board"], 12), "mill stones are known")


func _protection() -> void:
	# They hold a mill on 8, 9, 10 and one free stone on 20.
	var st := _pos([0, 1, 5], [8, 9, 10, 20], 0, [1, 0])
	st = R.play(st, R.place_code(2))
	expect(st["taking"], "the mill is closed")
	expect(R.can_take(st) == [20], "only the free stone may be taken: %s" % [R.can_take(st)])
	expect(R.shielded(st) == [8, 9, 10], "the three in the mill are shielded: %s" % [R.shielded(st)])
	expect(R.play(st, R.take_code(9)) == st, "a stone in a mill is refused while a free one exists")
	# Every stone they have is in a mill: then any may be taken.
	var all := _pos([0, 1, 5], [8, 9, 10], 0, [1, 0])
	all = R.play(all, R.place_code(2))
	expect(R.can_take(all) == [8, 9, 10] and R.shielded(all).is_empty(), "when all are in mills, all may be taken")
	expect(R.play(all, R.take_code(9))["board"][9] == 0, "and one is")


func _double_mill() -> void:
	# 2 closes the top line (0, 1, 2) and the right line (2, 3, 4) at once.
	var st := _pos([0, 1, 3, 4], [8, 12, 16, 20], 0, [1, 1])
	st = R.play(st, R.place_code(2))
	expect(st["taking"] and st["mills"].size() == 2, "one stone closes two mills")
	st = R.play(st, R.take_code(8))
	expect(not st["taking"] and st["turn"] == 1 and R.count(st, 1) == 3, "two mills at once still take one stone")


func _moving() -> void:
	var st := _pos([0, 9, 20], [4, 5, 13, 22])
	expect(R.phase(st, 0) == "fly" and R.phase(st, 1) == "move", "three stones fly, four move")
	st = _pos([0, 9, 20, 23], [4, 5, 13, 22])
	expect(R.phase(st, 0) == "move", "with four stones you move")
	expect(R.targets(st, 0) == [1, 7], "a corner stone has its two neighbours: %s" % [R.targets(st, 0)])
	expect(R.targets(st, 9) == [1, 8, 10, 17], "a crossing has four: %s" % [R.targets(st, 9)])
	expect(R.targets(st, 23) == [15, 16], "an occupied neighbour is no target: %s" % [R.targets(st, 23)])
	expect(R.targets(st, 4).is_empty() and R.targets(st, 2).is_empty(), "their stone and an empty point have no targets for you")
	expect(R.play(st, R.move_code(0, 2)) == st, "two steps along a line is refused")
	expect(R.play(st, R.move_code(0, 8)) == st, "corners do not cross rings")
	expect(R.play(st, R.move_code(4, 3)) == st, "you cannot move their stone")
	expect(R.play(st, R.place_code(2)) == st, "no placing once the hand is empty")
	var moved := R.play(st, R.move_code(0, 1))
	expect(moved["board"][0] == 0 and moved["board"][1] == 1 and moved["turn"] == 1, "a stone slides one step")
	expect(R.sources(st) == [0, 9, 20, 23], "every stone with a free neighbour may move: %s" % [R.sources(st)])
	# A mill opened and closed again counts again.
	var mill := _pos([0, 1, 2, 20], [8, 12, 13, 22], 0)
	mill = R.play(mill, R.move_code(1, 9))
	expect(not mill["taking"], "opening a mill takes nothing")
	mill = R.play(mill, R.move_code(12, 11))
	mill = R.play(mill, R.move_code(9, 1))
	expect(mill["taking"], "closing it again is a new mill")
	# A stone that leaves a line and returns in one go cannot count the point it left.
	expect(not R.closes_mill(_pos([0, 1, 9], [8])["board"], 0, 1, 2), "moving along a line does not close it")


func _flying() -> void:
	var st := _pos([0, 9, 20], [4, 5, 13, 22])
	expect(R.targets(st, 0).size() == 24 - 7, "with three stones any empty point is a target")
	var flown := R.play(st, R.move_code(0, 18))
	expect(flown["board"][18] == 1 and flown["board"][0] == 0, "a flying stone lands anywhere empty")
	expect(R.play(st, R.move_code(0, 4)) == st, "but not on a stone")
	var grounded := _pos([0, 9, 20], [4, 5, 13, 22], 0, [0, 0], false)
	expect(R.phase(grounded, 0) == "move" and R.targets(grounded, 0) == [1, 7], "with flying off, three stones still slide")
	expect(R.play(grounded, R.move_code(0, 18)) == grounded, "and a jump is refused")
	var four := _pos([0, 9, 20, 23], [4, 5, 13], 1)
	expect(R.phase(four, 1) == "fly" and R.phase(four, 0) == "move", "each side flies on its own count")
	expect(R.phase(_pos([0, 9, 20], [4], 0, [2, 3]), 0) == "place", "nobody flies while stones are in the hand")


func _losing() -> void:
	# They have three; you close a mill and take one.
	var st := _pos([0, 1, 3, 20], [8, 12, 22], 0)
	st = R.play(st, R.move_code(3, 2))
	st = R.play(st, R.take_code(8))
	expect(R.is_over(st) and R.winner(st) == 0 and st["reason"] == "few", "a side with two stones has lost")
	expect(R.steps(st).is_empty() and R.play(st, R.move_code(0, 7)) == st, "nothing is played after the end")
	# Their four stones sit in corners. Your last stone shuts the last door.
	var jam := _pos([1, 7, 17, 23, 3, 5, 19, 13], [0, 16, 4, 20], 0)
	expect(not R.is_over(jam), "20 can still step to 21")
	jam = R.play(jam, R.move_code(13, 21))
	expect(R.is_over(jam) and R.winner(jam) == 0 and jam["reason"] == "blocked", "a side that cannot move has lost: %s" % jam["reason"])
	# With flying off, three shut-in stones lose; with flying on they fly out.
	var three := _pos([1, 7, 17, 23, 3, 13], [0, 16, 4], 0, [0, 0], false)
	three = R.play(three, R.move_code(13, 12))
	expect(not R.is_over(three), "4 can still step to 5")
	three = _pos([1, 7, 17, 23, 3, 5, 13], [0, 16, 4], 0, [0, 0], false)
	three = R.play(three, R.move_code(13, 12))
	expect(R.is_over(three) and three["reason"] == "blocked", "flying off: three shut-in stones lose")
	var free := _pos([1, 7, 17, 23, 3, 5, 13], [0, 16, 4], 0, [0, 0], true)
	free = R.play(free, R.move_code(13, 12))
	expect(not R.is_over(free), "flying on: three stones are never shut in")
	# Losing stones while placing does not end the game while the hand can still bring three.
	var early := _pos([0, 1], [8], 0, [7, 7])
	early = R.play(early, R.place_code(2))
	early = R.play(early, R.take_code(8))
	expect(not R.is_over(early) and R.total(early, 1) == 7, "seven left in the hand is not a loss")


func _draws() -> void:
	var st := _pos([0, 2, 4, 20], [8, 10, 12, 22], 0)
	var loop := [R.move_code(20, 21), R.move_code(22, 23), R.move_code(21, 20), R.move_code(23, 22)]
	for round_no in 2:
		for i in loop.size():
			expect(not R.is_over(st), "no draw before the third time (round %d step %d)" % [round_no, i])
			st = R.play(st, loop[i])
	expect(R.is_over(st) and R.winner(st) == -1 and st["reason"] == "repeat", "the same position a third time is a draw: %s" % st["reason"])
	var quiet := _pos([0, 2, 4, 20], [8, 10, 12, 22], 0)
	quiet["quiet"] = R.QUIET_LIMIT - 1
	quiet = R.play(quiet, R.move_code(20, 21))
	expect(R.is_over(quiet) and R.winner(quiet) == -1 and quiet["reason"] == "quiet", "%d moves with no mill is a draw" % R.QUIET_LIMIT)
	var woken := _pos([0, 1, 3, 20, 21], [8, 12, 13, 22], 0)
	woken["quiet"] = R.QUIET_LIMIT - 1
	woken = R.play(woken, R.move_code(3, 2))
	expect(not R.is_over(woken) and woken["quiet"] == 0, "a mill starts the count again")
	var placing := R.new_game(0, true)
	for p in [0, 8, 2, 10]:
		placing = R.play(placing, R.place_code(p))
	expect(placing["quiet"] == 0 and placing["seen"].is_empty(), "nothing is counted while stones are being placed")
	expect(R.QUIET_LIMIT == 100 and R.REPEAT_LIMIT == 3, "the documented limits")


func _replay() -> void:
	var moves := [R.place_code(0), R.place_code(8), R.place_code(1), R.place_code(12), R.place_code(2), R.take_code(8)]
	var st := R.replay(0, true, moves)
	expect(st["log"] == moves and st["by"] == [0, 1, 0, 1, 0, 0], "the log names each step and who made it")
	var step := R.new_game(0, true)
	for m in moves:
		step = R.play(step, m)
	expect(step == st, "replaying the log gives the same game")
	expect(R.replay(0, true, [R.place_code(0), R.place_code(0)]).is_empty(), "an illegal log is refused")
	expect(R.replay(0, true, [1.5]).is_empty() and R.replay(0, true, ["x"]).is_empty() and R.replay(3, true, []).is_empty(), "so is a damaged one")
	expect(R.replay(0, true, [0.0, 8.0])["log"] == [0, 8], "whole numbers read from JSON are accepted")
	expect(R.kind(R.place_code(5)) == "place" and R.kind(R.move_code(3, 4)) == "move" and R.kind(R.take_code(7)) == "take", "steps know their kind")
	expect(R.from(R.move_code(3, 4)) == 3 and R.to(R.move_code(3, 4)) == 4 and R.to(R.place_code(5)) == 5 and R.to(R.take_code(7)) == 7, "and their points")


## Thousands of random legal steps: the listed steps are exactly the accepted ones, stones are
## conserved, and every game ends.
func _random_games() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 271
	var reasons := {}
	var plies := 0
	for game in 60:
		var st := R.new_game(game % 2, game % 3 != 0)
		var guard := 0
		while not R.is_over(st) and guard < 2000:
			guard += 1
			var steps: Array = R.steps(st)
			if steps.is_empty():
				expect(false, "a game in play always has a step")
				break
			if guard % 7 == 0:
				for bad in [R.place_code(rng.randi() % 24), R.move_code(rng.randi() % 24, rng.randi() % 24), R.take_code(rng.randi() % 24)]:
					if not bad in steps:
						expect(R.play(st, bad) == st, "a step that is not listed is refused: %d" % bad)
			var before_total: int = R.total(st, 0) + R.total(st, 1)
			var code: int = steps[rng.randi() % steps.size()]
			var next := R.play(st, code)
			expect(next != st, "a listed step is accepted: %d" % code)
			var lost := 1 if R.kind(code) == "take" else 0
			expect(R.total(next, 0) + R.total(next, 1) == before_total - lost, "stones only leave by being taken")
			expect(next["board"].count(1) == R.count(next, 0) and next["board"].count(2) == R.count(next, 1), "counts match the board")
			st = next
			plies += 1
		expect(R.is_over(st), "game %d ends (%d steps)" % [game, guard])
		reasons[st["reason"]] = int(reasons.get(st["reason"], 0)) + 1
		expect(R.replay(st["first"], st["fly"], st["log"]) == st, "game %d replays to the same end" % game)
	print("random games: %d plies, ends %s" % [plies, reasons])
