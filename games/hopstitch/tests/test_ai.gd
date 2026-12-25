extends SceneTree
## The other sides: always a legal move, games between them end, each level beats the one
## below, the hint's reason is true, and a choice stays inside its time budget.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const BUDGET_MS := 250.0
const MAX_ROUNDS := 200
var checks := 0
var failures := 0
var slowest := 0.0
var longest := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	for n in [2, 3, 4, 6]:
		for level in AI.LEVELS:
			for g in 4:
				_game(range(n).map(func(_s: int) -> String: return level), g)
	var a := _series("steady", "gentle", 24)
	var b := _series("sharp", "steady", 24)
	print("win rate, two sides: steady over gentle %.2f, sharp over steady %.2f" % [a, b])
	expect(a >= 0.7, "steady beats gentle (%.2f)" % a)
	expect(b >= 0.6, "sharp beats steady (%.2f)" % b)
	_mixed()
	_no_loitering()
	_hints()
	expect(slowest <= BUDGET_MS, "slowest choice %.0f ms within %.0f ms" % [slowest, BUDGET_MS])
	print("ai checks=%d failures=%d slowest=%.0fms longest game=%d rounds" % [checks, failures, slowest, longest])
	quit(1 if failures > 0 else 0)


func _game(levels: Array, seed_no: int, first: int = 0, start: Dictionary = {}) -> Dictionary:
	var n := levels.size()
	var st := R.new_game(n, first) if start.is_empty() else start
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + seed_no
	while not R.is_over(st):
		var t := Time.get_ticks_usec()
		var m := AI.choose(st, levels[st["turn"]], rng)
		slowest = maxf(slowest, (Time.get_ticks_usec() - t) / 1000.0)
		if m.is_empty():
			expect(false, "%s: no move found" % [levels])
			return st
		var next := R.play(st, m["from"], m["to"])
		if next["log"].size() != st["log"].size() + 1:
			expect(false, "%s: illegal move %s" % [levels, m])
			return st
		st = next
		if st["log"].size() > MAX_ROUNDS * n:
			break
	longest = maxi(longest, st["log"].size() / n)
	expect(R.is_over(st), "%s seed %d: the game ends within %d rounds; home %s" % [levels, seed_no, MAX_ROUNDS, range(n).map(func(s: int) -> int: return R.home_count(st, s))])
	return st


func _series(x: String, y: String, games: int) -> float:
	var won := 0
	for g in games:
		var swap := g % 2 == 1
		var st := _game([y, x] if swap else [x, y], g, (g / 2) % 2)
		won += 1 if st["winner"] == (1 if swap else 0) else 0
	return won / float(games)


func _mixed() -> void:
	for g in 6:
		_game(["gentle", "sharp", "steady", "gentle", "sharp", "steady"], 50 + g, g)
		_game(["steady", "gentle", "sharp"], 60 + g, g % 3)


## A side that starts with buttons blocking its own point still clears it, and a game where
## you never leave home still lets the others win.
func _no_loitering() -> void:
	for level in AI.LEVELS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var st := R.new_game(2, 0)
		var back := 0
		while not R.is_over(st) and st["log"].size() < 600:
			if st["turn"] == 0:  # you only shuffle one button back and forth near home
				var mine: Array = R.all_moves(st)
				mine.sort_custom(func(a: Array, b: Array) -> bool: return R.distance(a[1], R.point(0)[0]) < R.distance(b[1], R.point(0)[0]))
				st = R.play(st, mine[back % 2][0], mine[back % 2][1])
				back += 1
			else:
				var m := AI.choose(st, level, rng)
				st = R.play(st, m["from"], m["to"])
		expect(st["winner"] == 1, "%s wins against a player who will not leave the point (%d in)" % [level, R.home_count(st, 1)])


func _hints() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var kinds := {}
	for g in 4:
		var st := R.new_game([2, 3][g % 2], 0)
		while not R.is_over(st):
			var h := AI.hint(st)
			kinds[h["kind"]] = int(kinds.get(h["kind"], 0)) + 1
			var tip: int = R.point(R.goal_of(st, st["turn"]))[0]
			var after := R.play(st, h["from"], h["to"])
			expect(after["log"].size() == st["log"].size() + 1, "a hint is a legal move")
			expect(h["path"] == after["paths"][-1], "and shows the path it takes")
			match h["kind"]:
				"win": expect(after["winner"] == st["turn"], "win means win")
				"trade": expect(st["board"][h["to"]] >= 0, "a trade has a partner")
				"home": expect(R.home_count(after, st["turn"]) == R.home_count(st, st["turn"]) + 1, "home brings one in")
				"hop": expect(h["hops"] > 0 and R.distance(h["from"], tip) - R.distance(h["to"], tip) == h["closer"] and h["closer"] > 0, "the hop's numbers are right")
				"tail": expect(h["closer"] > 0, "the last button gets closer")
				"setup": expect(h["next"] > h["gain"], "the next move gains more")
			st = after if rng.randf() < 0.7 else R.play(st, AI.choose(st, "steady", rng)["from"], AI.choose(st, "steady", rng)["to"])
	print("hint kinds ", kinds)
	expect(kinds.size() >= 5, "hints give different reasons")
