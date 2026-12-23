extends SceneTree
## Every rule in DESIGN.md, plus replay, undo and lane counting.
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
	_turns()
	_double_close()
	_random_games()
	_lanes()
	_bad_logs()
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _geometry() -> void:
	for n in R.SIZES:
		expect(R.edge_count(n) == 2 * n * (n + 1), "%d: edge count" % n)
		var uses := {}
		for b in n * n:
			var es: Array = R.box_edges(n)[b]
			expect(es.size() == 4, "a field has four sides")
			for e in es:
				uses[e] = int(uses.get(e, 0)) + 1
				expect(b in R.edge_boxes(n)[e], "edge %d knows field %d" % [e, b])
		expect(uses.size() == R.edge_count(n), "every edge borders a field")
		for e in uses:
			expect(uses[e] == R.edge_boxes(n)[e].size(), "edge %d borders %d fields" % [e, uses[e]])
			var p: Array = R.edge_posts(n, e)
			expect((p[1] - p[0]).length() == 1.0, "a hedge joins neighbouring posts")


func _turns() -> void:
	var st := R.new_game(4, 0)
	expect(st["turn"] == 0 and not R.is_over(st), "the chosen side starts")
	var sides: Array = R.box_edges(4)[0]
	st = R.play(st, sides[0])
	expect(st["turn"] == 1, "a hedge that closes nothing passes the turn")
	st = R.play(st, sides[1])
	st = R.play(st, sides[2])
	expect(st["turn"] == 1, "third side passes the turn")
	var before := st.duplicate(true)
	expect(R.play(st, sides[0]) == before, "a planted hedge cannot be planted again")
	expect(R.play(st, -1) == before and R.play(st, 999) == before, "off-board hedges are refused")
	st = R.play(st, sides[3])
	expect(st["turn"] == 1 and st["score"] == [0, 1] and st["boxes"][0] == 2, "closing a field scores and plants again")
	expect(before["score"] == [0, 0], "play returns a new state")
	expect(R.new_game(5, 1)["turn"] == 1, "either side can start")


func _double_close() -> void:
	# Two neighbouring fields that share their last open side.
	var st := R.new_game(4, 0)
	var a: Array = R.box_edges(4)[0]
	var b: Array = R.box_edges(4)[1]
	var shared := -1
	for e in a:
		if e in b:
			shared = e
	for e in a + b:
		if e != shared:
			st = R.play(st, e)
	var who: int = st["turn"]
	st = R.play(st, shared)
	expect(st["score"][who] == 2 and st["turn"] == who, "one hedge can close two fields")


func _random_games() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for g in 200:
		var n: int = R.SIZES[g % R.SIZES.size()]
		var st := R.new_game(n, g % 2)
		var trail: Array = [st]
		while not R.is_over(st):
			var open := R.open_edges(st)
			st = R.play(st, open[rng.randi() % open.size()])
			trail.append(st)
		expect(st["log"].size() == R.edge_count(n), "a game ends when every hedge is planted")
		expect(st["score"][0] + st["score"][1] == n * n, "every field is sown once")
		var w := R.winner(st)
		expect(w == (0 if st["score"][0] > st["score"][1] else (1 if st["score"][1] > st["score"][0] else -1)), "more fields wins")
		if g % 10 == 0:
			for i in trail.size():
				expect(R.replay(n, g % 2, st["log"].slice(0, i)) == trail[i], "replay of %d moves is exact" % i)


func _lanes() -> void:
	# 4x4 with every horizontal inside hedge planted: four open lanes of four fields.
	var st := R.new_game(4, 0)
	for r in range(1, 4):
		for c in 4:
			st = R.play(st, r * 4 + c)
	expect(R.lanes(4, st["drawn"]).size() == 2, "only the two middle rows have two planted sides yet")
	for r in [0, 4]:
		for c in 4:
			st = R.play(st, r * 4 + c)
	var ls := R.lanes(4, st["drawn"])
	expect(ls.size() == 4, "four corridors (%d)" % ls.size())
	for l in ls:
		expect(l["boxes"].size() == 4 and not l["loop"], "each corridor gives four fields")
	# A ring: the middle 2x2 of a 4x4, fenced around and with an open centre.
	st = R.new_game(4, 0)
	var ring := [5, 6, 9, 10]
	for b in ring:
		for e in R.box_edges(4)[b]:
			var inside := true
			for q in R.edge_boxes(4)[e]:
				inside = inside and q in ring
			if not inside:
				st = R.play(st, e)
	ls = R.lanes(4, st["drawn"]).filter(func(l: Dictionary) -> bool: return 5 in l["boxes"])
	expect(ls.size() == 1 and ls[0]["loop"] and ls[0]["boxes"].size() == 4, "a ring of four is a loop")
	expect(R.gives(4, st["drawn"], R.box_edges(4)[5].filter(func(e: int) -> bool: return st["drawn"][e] == 0)[0]) == 4, "opening the ring gives four")


func _bad_logs() -> void:
	expect(R.replay(5, 0, [1, 1]).is_empty(), "a repeated move is refused")
	expect(R.replay(5, 0, [60]).is_empty(), "an off-board move is refused")
	expect(R.replay(9, 0, []).is_empty(), "an unknown size is refused")
	expect(R.replay(5, 0, ["x"]).is_empty(), "text is refused")
	expect(R.replay(5, 0, [2.0, 3.0])["log"] == [2, 3], "numbers from JSON load as whole moves")
	expect(R.replay(5, 0, [2.5]).is_empty(), "fractions are refused")
