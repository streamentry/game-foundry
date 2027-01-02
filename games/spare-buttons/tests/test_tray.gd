extends SceneTree
## The rules (scripts/tray.gd). Written before the engine. Prints checks=N failures=M.

const Tray = preload("res://scripts/tray.gd")
const ButtonArt = preload("res://scripts/button_art.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## A tray with nothing on it and nothing announced: each test lays out its own.
func bare(size: int, kinds: int) -> Dictionary:
	var s := Tray.fresh(size, kinds, 7)
	for i in s["board"].size():
		s["board"][i] = Tray.EMPTY
	s["next"] = []
	s["score"] = 0
	s["sewn"] = 0
	s["lines"] = 0
	s["moves"] = 0
	s["over"] = false
	return s


func at(s: Dictionary, col: int, row: int) -> int:
	return row * int(s["size"]) + col


func put(s: Dictionary, kind: int, cells: Array) -> void:
	for c in cells:
		s["board"][at(s, c[0], c[1])] = kind


func occupied(s: Dictionary) -> int:
	var n := 0
	for v in s["board"]:
		if int(v) != Tray.EMPTY:
			n += 1
	return n


func _initialize() -> void:
	_test_fresh()
	_test_paths()
	_test_lines()
	_test_points()
	_test_moves()
	_test_arrivals()
	_test_over()
	_test_seeded()
	_test_daily()
	_test_same_buttons()
	_test_swept()
	_test_shapes()
	_test_round_trip()
	_test_random_games()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_fresh() -> void:
	for tray in [[7, 5], [8, 6], [9, 7]]:
		var s := Tray.fresh(tray[0], tray[1], 11)
		expect(s["board"].size() == tray[0] * tray[0], "a square tray of %d" % tray[0])
		expect(occupied(s) == Tray.START, "five buttons to start, got %d" % occupied(s))
		expect(s["next"].size() == Tray.COMING, "three announced")
		var seen := {}
		for entry in s["next"]:
			expect(int(entry[0]) >= 0 and int(entry[0]) < tray[1], "a kind of this tray")
			expect(int(s["board"][int(entry[1])]) == Tray.EMPTY, "announced on a free square")
			expect(not seen.has(int(entry[1])), "three different squares")
			seen[int(entry[1])] = true
		for v in s["board"]:
			expect(int(v) >= Tray.EMPTY and int(v) < tray[1], "only this tray's kinds")
		expect(Tray.find_lines(s["board"], tray[0]).is_empty(), "no line at the start")
		expect(s["score"] == 0 and s["sewn"] == 0 and s["over"] == false, "nothing scored yet")


func _test_paths() -> void:
	var s := bare(7, 5)
	put(s, 0, [[0, 0]])
	var reach := Tray.reachable(s, at(s, 0, 0))
	expect(reach.size() == 48, "an empty tray lets a button reach every other square (%d)" % reach.size())
	# A wall across row 1 shuts the button into row 0.
	put(s, 1, [[0, 1], [1, 1], [2, 1], [3, 1], [4, 1], [5, 1], [6, 1]])
	reach = Tray.reachable(s, at(s, 0, 0))
	expect(reach.size() == 6, "walled into its row: six squares (%d)" % reach.size())
	expect(not reach.has(at(s, 0, 2)), "cannot jump the wall")
	# A diagonal gap is no gap.
	var d := bare(7, 5)
	put(d, 0, [[0, 0]])
	put(d, 1, [[1, 0], [0, 1]])
	expect(Tray.reachable(d, at(d, 0, 0)).is_empty(), "no diagonal step")
	expect(Tray.path(d, at(d, 0, 0), at(d, 1, 1)).is_empty(), "no path, no move")
	var p := Tray.path(s, at(s, 0, 0), at(s, 3, 0))
	expect(p.size() == 4 and p[0] == at(s, 0, 0) and p[3] == at(s, 3, 0), "the path runs from start to end: %s" % str(p))
	for i in range(1, p.size()):
		var a := Vector2i(p[i - 1] % 7, p[i - 1] / 7)
		var b := Vector2i(p[i] % 7, p[i] / 7)
		expect(absi(a.x - b.x) + absi(a.y - b.y) == 1, "one square at a time")
	expect(Tray.reachable(s, at(s, 3, 3)).is_empty(), "an empty square moves nowhere")


func _test_lines() -> void:
	var directions := {
		"across": [[0, 2], [1, 2], [2, 2], [3, 2], [4, 2]],
		"down": [[5, 0], [5, 1], [5, 2], [5, 3], [5, 4]],
		"down right": [[0, 0], [1, 1], [2, 2], [3, 3], [4, 4]],
		"down left": [[6, 0], [5, 1], [4, 2], [3, 3], [2, 4]],
	}
	for name in directions:
		var s := bare(7, 5)
		put(s, 2, directions[name])
		expect(Tray.find_lines(s["board"], 7).size() == 5, "five %s" % name)
		var four := bare(7, 5)
		put(four, 2, directions[name].slice(0, 4))
		expect(Tray.find_lines(four["board"], 7).is_empty(), "four %s is no line" % name)
	# Mixed kinds do not count.
	var m := bare(7, 5)
	put(m, 2, [[0, 0], [1, 0], [2, 0], [3, 0]])
	put(m, 1, [[4, 0]])
	expect(Tray.find_lines(m["board"], 7).is_empty(), "one other kind breaks the line")
	# A row never wraps into the next.
	var w := bare(7, 5)
	put(w, 3, [[4, 0], [5, 0], [6, 0], [0, 1], [1, 1]])
	expect(Tray.find_lines(w["board"], 7).is_empty(), "no wrap around the edge")
	# Two lines through one square share it.
	var x := bare(7, 5)
	put(x, 4, [[0, 3], [1, 3], [2, 3], [3, 3], [4, 3], [2, 1], [2, 2], [2, 4], [2, 5]])
	expect(Tray.find_lines(x["board"], 7).size() == 9, "a cross of two fives is nine buttons")


func _test_points() -> void:
	expect(Tray.points_for(4) == 0, "four is nothing")
	var table := {5: 10, 6: 12, 7: 18, 8: 28, 9: 42, 10: 42}
	for n in table:
		expect(Tray.points_for(n) == table[n], "%d buttons give %d" % [n, table[n]])
	var x := bare(7, 5)
	put(x, 4, [[0, 3], [1, 3], [2, 3], [3, 3], [4, 3], [2, 1], [2, 2], [2, 4], [2, 5]])
	expect(Tray.points_of(x["board"], 7) == 20, "two fives sewn at once give 20, got %d" % Tray.points_of(x["board"], 7))


func _test_moves() -> void:
	# A move that completes a line sews it, scores, and brings no new buttons.
	var s := bare(7, 5)
	put(s, 1, [[0, 0], [1, 0], [2, 0], [3, 0], [4, 2]])
	put(s, 2, [[6, 6]])
	s["next"] = [[0, at(s, 0, 6)], [0, at(s, 1, 6)], [0, at(s, 2, 6)]]
	var announced: Array = s["next"].duplicate(true)
	var r := Tray.move(s, at(s, 4, 2), at(s, 4, 0))
	expect(r["ok"], "the move is allowed")
	expect(r["sewn"].size() == 5, "five sewn")
	expect(r["arrived"].is_empty(), "no arrivals after a line")
	expect(s["score"] == 10 and s["sewn"] == 5 and s["lines"] == 1, "score, buttons and lines counted")
	expect(occupied(s) == 1, "the line has left the tray")
	expect(s["next"] == announced, "the announced three wait")
	expect(s["moves"] == 1, "one move")
	# A move that sews nothing brings the three announced buttons onto their marks.
	var t := bare(7, 5)
	put(t, 1, [[3, 3]])
	t["next"] = [[0, at(t, 0, 6)], [2, at(t, 1, 6)], [3, at(t, 2, 6)]]
	var q := Tray.move(t, at(t, 3, 3), at(t, 3, 4))
	expect(q["ok"] and q["sewn"].is_empty(), "nothing sewn")
	expect(q["arrived"].size() == 3, "three arrive")
	expect(int(t["board"][at(t, 0, 6)]) == 0 and int(t["board"][at(t, 1, 6)]) == 2 and int(t["board"][at(t, 2, 6)]) == 3,
		"on their marks, in their kinds")
	expect(t["next"].size() == 3, "three new ones announced")
	for entry in t["next"]:
		expect(int(t["board"][int(entry[1])]) == Tray.EMPTY, "announced where free")
	# Refused moves change nothing.
	var u := bare(7, 5)
	put(u, 1, [[0, 0], [1, 0], [0, 1]])
	var before := JSON.stringify(u)
	for bad in [[at(u, 0, 0), at(u, 2, 2)], [at(u, 5, 5), at(u, 2, 2)], [at(u, 1, 0), at(u, 0, 1)],
			[at(u, 1, 0), at(u, 1, 0)], [-1, 3], [3, 999]]:
		var no := Tray.move(u, bad[0], bad[1])
		expect(not no["ok"], "refused: %s" % str(bad))
	expect(JSON.stringify(u) == before, "a refused move changes nothing")


func _test_arrivals() -> void:
	# The player sits on a mark: that button goes to another free square.
	var s := bare(7, 5)
	put(s, 1, [[3, 3]])
	s["next"] = [[0, at(s, 3, 4)], [2, at(s, 1, 6)], [3, at(s, 2, 6)]]
	var r := Tray.move(s, at(s, 3, 3), at(s, 3, 4))
	expect(r["ok"] and r["arrived"].size() == 3, "all three still arrive")
	expect(int(s["board"][at(s, 3, 4)]) == 1, "the player's button stays")
	var zeros := 0
	for v in s["board"]:
		if int(v) == 0:
			zeros += 1
	expect(zeros == 1, "the displaced one landed somewhere else")
	# An arriving button can finish a line, which is then sewn.
	var t := bare(7, 5)
	put(t, 2, [[0, 0], [1, 0], [2, 0], [3, 0]])
	put(t, 1, [[5, 5]])
	t["next"] = [[2, at(t, 4, 0)], [0, at(t, 0, 6)], [0, at(t, 1, 6)]]
	var q := Tray.move(t, at(t, 5, 5), at(t, 5, 4))
	expect(q["sewn"].size() == 5, "the arrival completes the line")
	expect(t["score"] == 10, "and it counts")
	expect(int(t["board"][at(t, 0, 0)]) == Tray.EMPTY, "sewn buttons leave")
	# Cards fill every twenty buttons.
	expect(Tray.cards(19) == 0 and Tray.cards(20) == 1 and Tray.cards(45) == 2, "a card holds twenty")


func _test_over() -> void:
	# Fill a tray with no lines except two free squares; the next arrivals end it.
	var s := bare(7, 5)
	for row in 7:
		for col in 7:
			s["board"][at(s, col, row)] = (col + 2 * row) % 5
	expect(Tray.find_lines(s["board"], 7).is_empty(), "the filler has no line")
	s["board"][at(s, 0, 0)] = Tray.EMPTY
	var from := at(s, 1, 0)
	s["next"] = [[0, at(s, 1, 0)], [1, at(s, 0, 0)], [2, at(s, 2, 0)]]
	var r := Tray.move(s, from, at(s, 0, 0))
	expect(r["ok"], "the last move is allowed")
	expect(r["arrived"].size() == 1, "only one square was free: one arrives")
	expect(s["over"] == true, "no free square ends the game")
	expect(not Tray.move(s, 0, 1)["ok"], "a finished tray takes no moves")


func _test_seeded() -> void:
	var a := Tray.fresh(8, 6, 12345)
	var b := Tray.fresh(8, 6, 12345)
	var c := Tray.fresh(8, 6, 12346)
	expect(JSON.stringify(a) == JSON.stringify(b), "the same seed deals the same tray")
	expect(JSON.stringify(a) != JSON.stringify(c), "another seed deals another")
	# The same moves on the same tray give the same buttons: take back and redo cannot reroll.
	var x := a.duplicate(true)
	var y := a.duplicate(true)
	for i in 12:
		var m := _some_move(x)
		if m.is_empty():
			break
		Tray.move(x, m[0], m[1])
		Tray.move(y, m[0], m[1])
	expect(JSON.stringify(x) == JSON.stringify(y), "moves replay exactly")


func _test_daily() -> void:
	expect(Tray.daily_seed("2027-01-02") == Tray.daily_seed("2027-01-02"), "a date gives one seed")
	expect(Tray.daily_seed("2027-01-02") != Tray.daily_seed("2027-01-03"), "another date, another seed")
	var a := Tray.fresh_daily("2027-01-02")
	var b := Tray.fresh_daily("2027-01-02")
	expect(JSON.stringify(a) == JSON.stringify(b), "today's tray is the same for everyone")
	expect(int(a["size"]) == 8 and int(a["kinds"]) == 6 and a["daily"] == "2027-01-02", "8 by 8, six kinds, dated")


## Two players of today's tray, one of whom keeps moving onto chalk marks: the kinds announced
## still come in the same order for both.
func _test_same_buttons() -> void:
	for date in ["2027-01-02", "2027-03-14", "2027-07-01"]:
		var a := Tray.fresh_daily(date)
		var b := Tray.fresh_daily(date)
		var told_a: Array = a["next"].map(func(e: Array) -> int: return e[0])
		var told_b: Array = told_a.duplicate()
		var displaced := 0
		for turn in 60:
			for who in 2:
				var s: Dictionary = a if who == 0 else b
				var told: Array = told_a if who == 0 else told_b
				if s["over"]:
					continue
				var m := _some_move(s, turn * (1 + who * 2) + who)
				if who == 0:
					for from in s["board"].size():
						var mark := int(s["next"][0][1])
						if int(s["board"][from]) != Tray.EMPTY and Tray.reachable(s, from).has(mark):
							m = [from, mark]
							displaced += 1
							break
				if m.is_empty():
					continue
				var r := Tray.move(s, m[0], m[1])
				if not r["arrived"].is_empty():
					for e in s["next"]:
						told.append(e[0])
		var shared := mini(told_a.size(), told_b.size())
		expect(displaced > 10, "%s: marks were stood on (%d)" % [date, displaced])
		expect(shared > 30 and told_a.slice(0, shared) == told_b.slice(0, shared), "%s: the same kinds in the same order (%d)" % [date, shared])


func _test_swept() -> void:
	var s := bare(7, 5)
	put(s, 1, [[0, 0], [1, 0], [2, 0], [3, 0], [4, 2]])
	s["next"] = [[0, at(s, 0, 6)], [2, at(s, 1, 6)], [3, at(s, 2, 6)]]
	var r := Tray.move(s, at(s, 4, 2), at(s, 4, 0))
	expect(r["sewn"].size() == 5 and r["arrived"].size() == 3, "a swept tray gets the coming three at once")
	expect(occupied(s) == 3 and s["next"].size() == 3 and not s["over"], "three to move, three more announced")
	expect(not _some_move(s).is_empty(), "play can go on")


## Color is never the only cue: no two kinds share an outline.
func _test_shapes() -> void:
	var seen: Array = []
	for kind in 7:
		var outline := ButtonArt.outline(kind, 1.0)
		var cells := PackedByteArray()
		for y in 20:
			for x in 20:
				cells.append(1 if Geometry2D.is_point_in_polygon(Vector2(-1.1 + x * 0.116, -1.1 + y * 0.116), outline) else 0)
		for other in seen.size():
			var differ := 0
			for i in cells.size():
				differ += int(cells[i] != seen[other][i])
			expect(differ >= 20, "kinds %d and %d differ in outline (%d places)" % [other, kind, differ])
		seen.append(cells)


func _test_round_trip() -> void:
	var s := Tray.fresh(8, 6, 99)
	for i in 5:
		var m := _some_move(s)
		Tray.move(s, m[0], m[1])
	var back: Dictionary = Tray.restore(JSON.parse_string(JSON.stringify(s)))
	expect(JSON.stringify(back) == JSON.stringify(s), "a tray survives JSON")
	# Damaged data is refused, never half loaded.
	var bad := [
		{}, {"size": 8}, null, [], "tray",
		_broken(s, "size", 6), _broken(s, "size", 12), _broken(s, "kinds", 2), _broken(s, "kinds", 20),
		_broken(s, "board", []), _broken(s, "board", "x"), _broken(s, "next", [[99, 0]]),
		_broken(s, "next", [[0, -5]]), _broken(s, "score", -1), _broken(s, "score", "ten"),
		_broken(s, "rng", "no"), _broken(s, "mix", 0), _broken(s, "over", true),
	]
	for d in bad:
		expect(Tray.restore(d).is_empty(), "refused: %s" % str(d).left(70))
	var hole: Dictionary = s.duplicate(true)
	hole["board"][0] = 9
	expect(Tray.restore(hole).is_empty(), "a kind the tray does not have is refused")


func _broken(s: Dictionary, key: String, value: Variant) -> Dictionary:
	var d := s.duplicate(true)
	d[key] = value
	return d


func _some_move(s: Dictionary, pick: int = 0) -> Array:
	var n: int = s["board"].size()
	for i in n:
		var from := (i + pick) % n
		if int(s["board"][from]) == Tray.EMPTY:
			continue
		var reach := Tray.reachable(s, from)
		if not reach.is_empty():
			return [from, reach[(pick * 7) % reach.size()]]
	return []


## Play many games to the end with arbitrary legal moves and hold the invariants.
func _test_random_games() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	var bad := 0
	var ended := 0
	var moves := 0
	for game in 90:
		var tray: Array = [[7, 5], [8, 6], [9, 7]][game % 3]
		var s := Tray.fresh(tray[0], tray[1], game * 31 + 5)
		for turn in 2000:
			var m := _some_move(s, rng.randi_range(0, 400))
			if m.is_empty():
				break
			var count := occupied(s)
			var r := Tray.move(s, m[0], m[1])
			moves += 1
			if not r["ok"]:
				bad += 1
			if not Tray.find_lines(s["board"], tray[0]).is_empty():
				bad += 1  # a line may never be left lying
			if occupied(s) != count + r["arrived"].size() - r["sewn"].size():
				bad += 1  # buttons neither appear nor vanish
			if s["over"]:
				if occupied(s) != tray[0] * tray[0]:
					bad += 1
				ended += 1
				break
			if s["next"].size() != mini(Tray.COMING, tray[0] * tray[0] - occupied(s)):
				bad += 1
	expect(bad == 0, "invariants held over %d moves (%d breaks)" % [moves, bad])
	expect(ended >= 80, "games end: %d of 90" % ended)
