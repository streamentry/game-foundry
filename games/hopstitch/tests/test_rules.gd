extends SceneTree
## Every rule in DESIGN.md: the board, steps and hop chains, staying in the point, the
## blocked point, turns with 2, 3, 4 and 6 sides, winning, replay and damaged logs.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_board()
	_steps_and_hops()
	_branches_and_loops()
	_staying_home()
	_blocked()
	_winning()
	_turns()
	_skips()
	_random_games()
	_bad_logs()
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## A two-sided position with only these buttons on the star.
func _put(places: Dictionary, turn: int = 0, seats: Array = [0, 3]) -> Dictionary:
	var st := R.new_game(seats.size(), 0)
	st["board"].fill(-1)
	for h in places:
		st["board"][h] = places[h]
	st["turn"] = turn
	return st


func _at(row: int, k: int) -> int:
	return R.row_holes(row)[k]


func _board() -> void:
	expect(R.count() == 121, "121 holes (%d)" % R.count())
	var seen := {}
	for s in 6:
		expect(R.point(s).size() == 10, "point %d has 10 holes" % s)
		for h in R.point(s):
			expect(not seen.has(h), "points do not overlap")
			seen[h] = true
		expect(R.point_of(R.point(s)[0]) == s, "a hole knows its point")
	expect(range(R.count()).filter(func(h: int) -> bool: return R.point_of(h) == -1).size() == 61, "61 holes in the middle")
	var widths := range(-8, 9).map(func(r: int) -> int: return R.row_holes(r).size())
	expect(widths == [1, 2, 3, 4, 13, 12, 11, 10, 9, 10, 11, 12, 13, 4, 3, 2, 1], "rows are the classic star: %s" % [widths])
	for h in R.count():
		for d in 6:
			var n := R.beside(h, d)
			expect(n == -1 or R.beside(n, (d + 3) % 6) == h, "neighbours agree")
	for s in 6:
		for h in R.point(s):
			expect(R.point_of(R.opposite(h)) == (s + 3) % 6, "opposite holes lie in opposite points")
	expect(R.point(0).has(_at(8, 0)) and R.point(3).has(_at(-8, 0)), "you start at the bottom and aim at the top")
	expect(R.pos(R.point(1)[0]).x < 0.0 and R.pos(R.point(5)[0]).x > 0.0, "points run clockwise from the bottom")


func _steps_and_hops() -> void:
	var c := _at(0, 4)
	var m := R.moves_from(_put({c: 0}), c)
	expect(m.size() == 6, "a lone button has six steps (%d)" % m.size())
	for to in m:
		expect(m[to] == [c, to], "a step is one stitch")
	var n := R.beside(c, 0)
	var far := R.beside(n, 0)
	m = R.moves_from(_put({c: 0, n: 1}), c)
	expect(m.has(far) and m[far] == [c, far] and not m.has(n), "hops over any neighbour, never onto it")
	expect(m.size() == 6, "five steps and a hop")
	m = R.moves_from(_put({c: 0, n: 0}), c)
	expect(m.has(far), "hops over your own buttons too")
	m = R.moves_from(_put({c: 0, n: 1, far: 1}), c)
	expect(not m.has(far) and m.size() == 5, "no hop into a taken hole or over two")
	expect(R.moves_from(_put({c: 1}), c).is_empty(), "only the side to move has moves")
	var st := R.play(_put({c: 0, n: 1, _at(-8, 0): 1}), c, far)
	expect(st["board"][n] == 1 and st["board"][far] == 0 and st["board"][c] == -1, "nothing is captured")


## A ladder of single buttons: hop, turn, hop again, with a fork.
func _branches_and_loops() -> void:
	var c := _at(0, 4)
	var places := {c: 0}
	var here := c
	var want := [c]
	for d in [0, 1, 0, 1]:  # zigzag chain of four hops
		var over := R.beside(here, d)
		places[over] = 1
		here = R.beside(over, d)
		want.append(here)
	var m := R.moves_from(_put(places), c)
	expect(m.has(here) and m[here] == want, "a chain of four hops keeps every landing: %s" % [m.get(here)])
	var side := R.beside(want[2], 5)  # a fork after the second hop
	places[side] = 0
	m = R.moves_from(_put(places), c)
	expect(m.has(R.beside(side, 5)) and m[R.beside(side, 5)].size() == 4, "a chain can fork")
	expect(m.has(want[1]) and m.has(want[2]), "and may stop at any landing")
	# A ring of six buttons around a hole: the chain can run round it but never lands twice.
	var ring := {c: 0}
	here = c
	for d in [0, 2, 4]:
		ring[R.beside(here, d)] = 1
		here = R.beside(R.beside(here, d), d)
	expect(here == c, "the triangle closes")
	m = R.moves_from(_put(ring), c)
	expect(not m.has(c), "a chain never ends where it began")
	for to in m:
		var once := {}
		for h in m[to]:
			expect(not once.has(h), "no hole twice in one chain")
			once[h] = true
	# Hopping over the hole the button left is not possible.
	var a := R.beside(c, 0)
	m = R.moves_from(_put({c: 0, a: 1}), c)
	for to in m:
		expect(m[to].size() == 2, "the left hole is empty, so nothing hops over it")


func _staying_home() -> void:
	var goal: Array = R.point(3)
	for h in goal:
		var m := R.moves_from(_put({h: 0}), h)
		expect(m.keys().all(func(to: int) -> bool: return to in goal), "a button in the far point stays there")
	var own: Array = R.point(0)
	var out := own.filter(func(h: int) -> bool: return R.moves_from(_put({h: 0}), h).keys().any(func(to: int) -> bool: return not to in own))
	expect(out.size() == 4, "the front row of your own point can leave")


## Buttons that never leave their start cannot stop you: see DESIGN.md, Rules.
func _blocked() -> void:
	var goal: Array = R.point(3)
	var stay: int = goal[goal.size() - 1]
	for h in goal:  # a front-row hole, next to the middle
		if range(6).any(func(d: int) -> bool: return R.beside(h, d) >= 0 and R.point_of(R.beside(h, d)) == -1):
			stay = h
	var outside := -1
	for d in 6:
		var b := R.beside(stay, d)
		if b >= 0 and R.point_of(b) == -1:
			outside = b
	var places := {}
	for h in goal:
		places[h] = 0
	places[stay] = 1
	places[outside] = 0
	var st := _put(places)
	expect(R.moves_from(st, outside).has(stay), "nine in and one blocked: the last may trade places")
	expect(R.is_trade(st, stay), "and it is known as a trade")
	var won := R.play(st, outside, stay)
	expect(won["winner"] == 0 and won["board"][outside] == 1 and won["board"][stay] == 0, "the blocker moves out, and you win")
	expect(st["winner"] == -1, "a full point with a foreign button is not a win yet")
	# Fewer than five of yours in a point that is not full: no trade.
	var few := {stay: 1, outside: 0, goal[0]: 0}
	expect(not R.moves_from(_put(few), outside).has(stay), "no trades early on")
	var five := {stay: 1, outside: 0}
	for h in goal:
		if h != stay and five.values().count(0) < 6:
			five[h] = 0
	expect(R.moves_from(_put(five), outside).has(stay), "from five buttons in, trades are open")
	# A full point with nine blockers still opens.
	var full := {outside: 0}
	for h in goal:
		full[h] = 1
	expect(R.moves_from(_put(full), outside).has(stay), "a full point always trades")
	# Inside the point your own buttons may trade deeper too.
	var inner := places.duplicate()
	expect(not R.moves_from(_put(inner), goal[0]).has(goal[1]), "never with your own button")
	# The one who was traded out cannot trade back: that point is not its goal.
	expect(not R.moves_from(_put({outside: 1, stay: 0}, 1), outside).has(stay), "no trading back")


func _winning() -> void:
	var goal: Array = R.point(3)
	var places := {}
	for h in goal:
		places[h] = 0
	var last: int = goal[0]
	places.erase(last)
	for d in 6:
		var b := R.beside(last, d)
		if b >= 0 and not b in goal:
			places[b] = 0
			var st := R.play(_put(places), b, last)
			expect(st["winner"] == 0 and R.is_over(st), "filling the far point wins")
			expect(R.all_moves(st).is_empty(), "and ends the game")
			places.erase(b)
			break
	expect(R.home_count(R.new_game(2, 0), 0) == 0, "nobody starts home")


func _turns() -> void:
	expect(R.SEATS == {2: [0, 3], 3: [0, 2, 4], 4: [0, 1, 3, 4], 6: [0, 1, 2, 3, 4, 5]}, "the classic seats")
	for n in R.SEATS:
		var st := R.new_game(n, 0)
		expect(Array(st["board"]).filter(func(v: int) -> bool: return v >= 0).size() == n * 10, "%d sides: ten buttons each" % n)
		for i in n:
			expect(R.start_of(st, i) == R.SEATS[n][i] and R.goal_of(st, i) == (R.SEATS[n][i] + 3) % 6, "the goal is the point across")
		var order: Array = []
		for i in n * 2:
			order.append(st["turn"])
			var m: Array = R.all_moves(st)
			st = R.play(st, m[0][0], m[0][1])
		expect(order == range(n) + range(n), "%d sides take turns in order: %s" % [n, order])
		expect(R.new_game(n, n - 1)["turn"] == n - 1, "any side can start")
	expect(R.all_moves(R.new_game(2, 0)).size() == 14, "14 first moves, as on a real board (%d)" % R.all_moves(R.new_game(2, 0)).size())
	var st := R.new_game(3, 0)
	var before := st.duplicate(true)
	expect(R.play(st, 0, 0) == before and R.play(st, -4, 999) == before, "illegal moves change nothing")


## A side that cannot move is passed over instead of locking the game.
func _skips() -> void:
	var c := _at(0, 4)
	var stuck := _at(-8, 0)
	var places := {c: 0, stuck: 1}
	for h in [_at(-7, 0), _at(-7, 1), _at(-6, 0), _at(-6, 2)]:
		places[h] = 0
	var st := _put(places)
	st = R.play(st, c, R.beside(c, 0))
	expect(st["turn"] == 0 and not R.is_over(st), "a side with no move is passed over")


func _random_games() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for g in 12:
		var n: int = [2, 3, 4, 6][g % 4]
		var st := R.new_game(n, g % n)
		var trail: Array = [st]
		for i in 150:
			var m: Array = R.all_moves(st)
			if m.is_empty():
				break
			var pick: Array = m[rng.randi() % m.size()]
			var inside := range(n).map(func(s: int) -> int: return R.home_count(st, s))
			st = R.play(st, pick[0], pick[1])
			for s in n:
				expect(st["board"].count(s) == 10, "every side keeps ten buttons")
				expect(R.home_count(st, s) >= inside[s], "buttons never leave the far point")
			trail.append(st)
		for i in range(0, trail.size(), 25):
			expect(R.replay(n, g % n, st["log"].slice(0, i)) == trail[i], "replay of %d moves is exact" % i)


func _bad_logs() -> void:
	expect(R.replay(5, 0, []).is_empty(), "five sides have no fair star")
	expect(R.replay(2, 7, []).is_empty(), "an unknown starter is refused")
	expect(R.replay(2, 0, [[0, 0]]).is_empty(), "an illegal move is refused")
	expect(R.replay(2, 0, ["x"]).is_empty() and R.replay(2, 0, [[1]]).is_empty() and R.replay(2, 0, [[1.5, 2]]).is_empty() and R.replay(2, 0, [[999, 1]]).is_empty(), "nonsense is refused")
	var m: Array = R.all_moves(R.new_game(2, 0))[0]
	expect(R.replay(2, 0, [[float(m[0]), float(m[1])]])["log"] == [[m[0], m[1]]], "numbers from JSON load as whole moves")
