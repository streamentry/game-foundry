extends SceneTree
## Every ladder can be climbed: a second search, written apart from scripts/solver.gd, measures the
## shortest route over every accepted word; the stored route, `par` and `limit` must agree with it.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const Words = preload("res://scripts/words.gd")
const WordList = preload("res://scripts/word_list.gd")
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
var checks := 0
var failures := 0
var all := {}


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## Layer by layer from START, trying all 26 letters in all four places. Shares no code with the game.
func _shortest(start: String, goal: String) -> int:
	var seen := {start: true}
	var layer: Array = [start]
	var steps := 0
	while not layer.is_empty():
		if seen.has(goal):
			return steps
		steps += 1
		var next: Array = []
		for word in layer:
			for i in 4:
				for letter in LETTERS:
					var other: String = word.substr(0, i) + letter + word.substr(i + 1)
					if all.has(other) and not seen.has(other):
						seen[other] = true
						next.append(other)
		layer = next
	return -1


func _initialize() -> void:
	for word in (WordList.KNOWN + WordList.MORE).split(" ", false):
		all[word] = true
	expect(Factory.COUNT == 200, "200 ladders")
	var ends := {}
	var last_par := 0
	var tally := {}
	for index in Factory.COUNT:
		var level: Dictionary = Factory.make(index)
		var board := index + 1
		var name := "ladder %d (%s to %s)" % [board, level["start"], level["goal"]]
		var par := int(level["par"])
		tally[par] = int(tally.get(par, 0)) + 1
		expect(_shortest(level["start"], level["goal"]) == par, name + ": par is the true shortest route")
		expect(int(level["limit"]) == par + 2, name + ": two rungs to spare")
		expect(Solver.distance(level, []) == par, name + ": the game's own solver agrees")
		var route: Array = level["route"]
		expect(route.size() == par and Rules.valid_path(level, route) and Rules.complete(level, route), name + ": the stored route wins")
		for word in route:
			expect(Words.is_known(word), "%s: %s on the stored route is a known word" % [name, word])
		for word in [level["start"], level["goal"]]:
			expect(not ends.has(word), "%s: %s starts or ends one ladder only" % [name, word])
			ends[word] = true
		# Follow the solver from START: it must win in exactly par steps.
		var path: Array = []
		while not Rules.complete(level, path) and path.size() < 9:
			var next := Solver.next_word(level, path)
			if Rules.check_step(level, path, next) != "":
				break
			path.append(next)
		expect(Rules.complete(level, path) and path.size() == par, name + ": the solver climbs it in par steps")
		# Difficulty: never two steps longer than the one before; every ninth is a breather.
		if board % 9 == 0 and board > 4:
			expect(par < last_par, name + ": a breather is shorter than the ladder before it")
		elif board > 1 and (board - 1) % 9 != 0:
			expect(par >= last_par and par <= last_par + 1, name + ": the climb grows by one at most")
		last_par = par
	expect(int(Factory.make(0)["par"]) == 2 and int(Factory.make(199)["par"]) == 6, "from two steps to six")
	print("solver checks=%d failures=%d ladders=%d by par %s" % [checks, failures, Factory.COUNT, tally])
	quit(1 if failures else 0)
