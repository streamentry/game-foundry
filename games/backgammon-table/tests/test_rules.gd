extends SceneTree
## Pure rules and the computer: setup, seeded dice, legal steps (bar, hits, blocks, bearing
## off, overshoot), the "use as many dice as you can" and "larger die" rules checked against
## an independent brute-force walk, doubles, scoring, immutability, save validation, and whole
## games between every pair of levels.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("rules watchdog")
		quit(1))
	call_deferred("_run")


## A state from pips -> counts. Checkers not listed count as borne off so each side keeps 15.
func make(me_pts: Dictionary, opp_pts: Dictionary, left: Array, turn: int = 0) -> Dictionary:
	var rows: Array = []
	for pts in [me_pts, opp_pts]:
		var row: Array = []
		row.resize(26)
		row.fill(0)
		var used := 0
		for p in pts:
			row[p] = pts[p]
			used += int(pts[p])
		row[0] += R.CHECKERS - used
		rows.append(row)
	return {"b": rows, "turn": turn, "phase": "move", "dice": left.duplicate(), "left": left.duplicate(),
		"seed": 1, "rolls": 1, "winner": -1, "result": {}, "number": 1}


func steps_text(steps: Array) -> String:
	var out: Array[String] = []
	for s in steps:
		out.append("%d>%d(%d)" % [s["from"], s["to"], s["die"]])
	return " ".join(out)


func has_step(steps: Array, from: int, to: int, die: int = -1) -> bool:
	for s in steps:
		if s["from"] == from and s["to"] == to and (die < 0 or s["die"] == die):
			return true
	return false


func _run() -> void:
	_setup_and_dice()
	_steps()
	_bar()
	_bear_off()
	_must_use()
	_doubles()
	_scoring()
	_immutability_and_saves()
	_pip_count()
	_brute_force_agreement()
	_computer()
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _setup_and_dice() -> void:
	var row := R.initial_side()
	var total := 0
	for v in row:
		total += int(v)
	expect(total == 15 and row[24] == 2 and row[13] == 5 and row[8] == 3 and row[6] == 5, "standard start: 2 on 24, 5 on 13, 3 on 8, 5 on 6")
	expect(R.pips(row) == 167, "start pip count is 167 (%d)" % R.pips(row))
	expect(R.roll_at(7, 3) == R.roll_at(7, 3), "the same seed and roll number give the same dice")
	var differ := false
	for n in range(0, 20):
		differ = differ or R.roll_at(7, n) != R.roll_at(7, 0)
	expect(differ, "different roll numbers give different dice")
	var seen := {}
	for n in range(0, 300):
		for v in R.roll_at(99, n):
			expect(v >= 1 and v <= 6, "a die is between 1 and 6")
			seen[v] = true
	expect(seen.size() == 6, "all six faces appear in 600 dice")
	for number in range(1, 40):
		var g := R.new_game(number)
		expect(R.valid(g) and g["phase"] == "move" and (g["left"] as Array).size() == 2, "game %d opens with a valid two-dice move" % number)
		var d: Array = g["dice"]
		expect(d[0] != d[1], "the opening roll is never a tie")
		expect(g["turn"] == (0 if d[0] > d[1] else 1), "the higher opening die moves first")
	var g1 := R.new_game(5)
	var g2 := R.new_game(5)
	expect(R.key(g1) == R.key(g2) and g1["dice"] == g2["dice"], "a game number always opens the same way")
	var s := R.end_turn(R.new_game(1))
	var r1 := R.roll(s)
	expect(r1["phase"] == "move" and r1["rolls"] == s["rolls"] + 1, "rolling advances the roll counter")
	expect(R.roll(s)["dice"] == r1["dice"], "rolling the same state twice gives the same dice")
	var dbl := R.with_roll(s, 4, 4)
	expect((dbl["left"] as Array) == [4, 4, 4, 4], "doubles give four moves")


func _steps() -> void:
	# A step onto an open point, onto your own, onto a lone checker (a hit) and onto a made point (blocked).
	var st := make({13: 2, 6: 2}, {19: 2}, [6, 1])
	var steps := R.legal(st)
	expect(has_step(steps, 13, 7, 6) and has_step(steps, 13, 12, 1), "open points are legal")
	var blocked := make({13: 1}, {18: 2}, [6, 3])   # my point 7 is opp pip 18
	expect(not has_step(R.legal(blocked), 13, 7), "a point held by two opposing checkers is blocked")
	expect(has_step(R.legal(blocked), 13, 10), "the other die still plays")
	var hit := make({13: 1}, {18: 1}, [6, 3])
	var hs := R.legal(hit)
	var hs6 := hs.filter(func(x: Dictionary) -> bool: return x["die"] == 6)
	expect(hs6.size() == 1 and hs6[0]["hit"] == true, "a lone opposing checker can be hit")
	var after := R.apply_step(hit, hs6[0])
	expect(after["b"][1][25] == 1 and after["b"][1][18] == 0 and after["b"][0][7] == 1 and after["b"][0][13] == 0, "a hit sends the checker to the other bar")
	expect(after["left"] == [3], "the used die leaves the list")
	var own := make({13: 1, 7: 1}, {}, [6, 1])
	expect(has_step(R.legal(own), 13, 7, 6), "landing on your own checker is fine")


func _bar() -> void:
	var st := make({25: 1, 13: 2}, {}, [3, 5])
	var steps := R.legal(st)
	expect(steps.size() == 2 and has_step(steps, 25, 22, 3) and has_step(steps, 25, 20, 5), "with a checker on the bar only the bar can move")
	expect(not has_step(steps, 13, 10), "other checkers wait while you are on the bar")
	# Entry blocked on one die: opp holds my point 22 (opp pip 3).
	var one := make({25: 1, 13: 2}, {3: 2}, [3, 5])
	var s1 := R.legal(one)
	expect(has_step(s1, 25, 20, 5) and not has_step(s1, 25, 22, 3), "a blocked entry point is refused")
	# After entering with the 5, the 3 plays from anywhere.
	var entered := R.apply_step(one, {"from": 25, "to": 20, "die": 5, "hit": false})
	expect(has_step(R.legal(entered), 13, 10, 3), "after entering, the other die plays from any point")
	# Fully closed board: no legal move at all.
	var closed_opp := {1: 2, 2: 2, 3: 2, 4: 2, 5: 2, 6: 2}
	var shut := make({25: 1, 13: 2}, closed_opp, [3, 5])
	expect(R.legal(shut).is_empty(), "a closed home board leaves no entry")
	expect(R.turn_finished(shut), "no legal move ends the turn")
	# Entering with a hit.
	var enter_hit := make({25: 1}, {3: 1}, [3, 5])
	var eh := R.legal(enter_hit).filter(func(x: Dictionary) -> bool: return x["die"] == 3)
	expect(eh.size() == 1 and eh[0]["hit"] == true and eh[0]["to"] == 22, "entering can hit a lone checker")
	# Two on the bar need two entries.
	var two := make({25: 2}, {}, [2, 4])
	var t1 := R.apply_step(two, R.legal(two)[0])
	expect(t1["b"][0][25] == 1 and not (R.legal(t1).is_empty()), "the second bar checker enters with the second die")


func _bear_off() -> void:
	var home := make({6: 2, 3: 1, 1: 1}, {}, [3, 6])
	var s := R.legal(home)
	expect(has_step(s, 3, 0, 3), "an exact die bears a checker off")
	expect(has_step(s, 6, 0, 6), "an exact six bears off from the six point")
	var over := make({5: 1, 2: 1}, {}, [6, 4])
	var so := R.legal(over)
	expect(has_step(so, 5, 0, 6), "a larger die bears off the highest checker")
	expect(not has_step(so, 2, 0, 6), "a larger die may not bear off a lower checker while a higher one stays")
	expect(has_step(so, 2, 0, 4) or has_step(so, 5, 1, 4), "the four plays elsewhere: %s" % steps_text(so))
	var low := make({3: 1, 2: 1}, {}, [6, 5])
	var sl := R.legal(low)
	expect(has_step(sl, 3, 0, 6) and has_step(sl, 3, 0, 5), "with nothing higher, larger dice bear off the highest checker")
	expect(not has_step(sl, 2, 0, 6), "the lower checker still waits for its own turn")
	var away := make({7: 1, 2: 1}, {}, [3, 2])
	expect(not has_step(R.legal(away), 2, 0, 2) and not has_step(R.legal(away), 2, 0, 3), "no bearing off with a checker outside home")
	var on_bar := make({25: 1, 2: 1}, {}, [3, 2])
	expect(not has_step(R.legal(on_bar), 2, 0), "no bearing off with a checker on the bar")
	var low_die := make({6: 1, 3: 1}, {}, [2, 1])
	expect(not has_step(R.legal(low_die), 3, 0, 2), "a small die does not bear off a larger point")
	var st := make({2: 1, 1: 1}, {}, [2, 1])
	var a := R.apply_step(st, {"from": 2, "to": 0, "die": 2, "hit": false})
	expect(a["b"][0][0] == 14 and a["phase"] == "move", "bearing off counts the checker")
	var b := R.apply_step(a, {"from": 1, "to": 0, "die": 1, "hit": false})
	expect(b["phase"] == "over" and b["winner"] == 0 and b["b"][0][0] == 15, "the 15th checker off wins at once")
	expect(R.legal(b).is_empty(), "a finished game has no moves")


func _must_use() -> void:
	# Both dice can be played only in one order: 6 then 3.
	var order := make({9: 1}, {19: 2}, [6, 3])
	var s := R.legal(order)
	expect(s.size() == 1 and has_step(s, 9, 3, 6), "only the order that plays both dice is legal: %s" % steps_text(s))
	var n := R.apply_step(order, s[0])
	expect(has_step(R.legal(n), 3, 0, 3), "and the second die then bears off")
	# Only one die can be played at all: the larger must be used.
	var larger := make({12: 1}, {22: 2}, [5, 4])
	var sl := R.legal(larger)
	expect(sl.size() == 1 and has_step(sl, 12, 7, 5), "when only one die can be played it must be the larger: %s" % steps_text(sl))
	# The larger cannot be played, so the smaller is legal.
	var smaller := make({12: 1}, {18: 2, 22: 2}, [5, 4])
	var ss := R.legal(smaller)
	expect(ss.size() == 1 and has_step(ss, 12, 8, 4), "when only the smaller can be played it is legal: %s" % steps_text(ss))
	# Nothing playable.
	var none := make({12: 1}, {18: 2, 17: 2, 22: 2, 21: 2}, [5, 4])
	expect(R.legal(none).is_empty(), "no legal steps when both dice are blocked")


func _doubles() -> void:
	var st := R.with_roll(R.end_turn(R.new_game(1)), 3, 3)
	var plays := R.plays(st)
	expect(plays.size() > 5, "doubles from the start have many plays (%d)" % plays.size())
	var all_four := true
	for p in plays:
		all_four = all_four and (p["steps"] as Array).size() == 4
	expect(all_four, "every double plays all four moves")
	# Doubles blocked part-way: a lone back checker against a prime plays fewer.
	var prime := make({24: 1}, {1: 2, 2: 2, 3: 2, 4: 2, 5: 2, 6: 2}, [3, 3, 3, 3])
	var ps := R.plays(prime)
	expect(ps.size() >= 1, "a short double still has plays")
	var inner := make({10: 1}, {16: 2}, [3, 3, 3, 3])   # opp pip 16 = my point 9 is the only blocker for 10-... 10->7->4->1->off? home needed
	var ip := R.plays(inner)
	expect(ip.size() >= 1 and (ip[0]["steps"] as Array).size() >= 1, "doubles can run a checker home")


func _scoring() -> void:
	var win_single := make({1: 1}, {20: 1, 10: 14}, [1])
	win_single["b"][0][0] = 14
	win_single["b"][1][0] = 1
	win_single["b"][1][10] = 13
	var w := R.apply_step(win_single, {"from": 1, "to": 0, "die": 1, "hit": false})
	expect(w["phase"] == "over" and w["result"]["kind"] == "single", "a loser with one checker off lost a single game")
	var gam := make({1: 1}, {10: 15}, [1])
	gam["b"][0][0] = 14
	var g := R.apply_step(gam, {"from": 1, "to": 0, "die": 1, "hit": false})
	expect(g["result"]["kind"] == "gammon", "no checkers off is a gammon")
	var bg := make({1: 1}, {20: 14, 21: 1}, [1])
	bg["b"][0][0] = 14
	var b := R.apply_step(bg, {"from": 1, "to": 0, "die": 1, "hit": false})
	expect(b["result"]["kind"] == "backgammon", "no checkers off and one in the winner's home board is a backgammon")
	var bar := make({1: 1}, {10: 14, 25: 1}, [1])
	bar["b"][0][0] = 14
	expect(R.apply_step(bar, {"from": 1, "to": 0, "die": 1, "hit": false})["result"]["kind"] == "backgammon", "a checker on the bar also counts")
	expect(R.points("single", false) == 1 and R.points("gammon", false) == 1 and R.points("backgammon", false) == 1, "with the option off every win scores 1")
	expect(R.points("single", true) == 1 and R.points("gammon", true) == 2 and R.points("backgammon", true) == 2, "with gammon counts double, a gammon scores 2")
	# The computer can win too.
	var cw := make({20: 15}, {1: 1}, [1], 1)
	cw["b"][1][0] = 14
	cw["b"][0][0] = 0
	cw["b"][0][20] = 15
	var c := R.apply_step(cw, {"from": 1, "to": 0, "die": 1, "hit": false})
	expect(c["phase"] == "over" and c["winner"] == 1, "the computer wins when its 15th checker goes off")


func _immutability_and_saves() -> void:
	var st := R.new_game(9)
	var before := R.key(st)
	var steps := R.legal(st)
	var _n := R.apply_step(st, steps[0])
	expect(R.key(st) == before, "applying a step does not change the state it was given")
	expect(R.valid(st), "a fresh game is valid")
	var parsed: Variant = JSON.parse_string(JSON.stringify(st))
	expect(R.valid(parsed), "a game survives JSON (floats from save files)")
	var norm := R.normalised(parsed)
	expect(R.key(norm) == R.key(st), "normalised restores integer values")
	var bad := R.copy(st)
	bad["b"][0][5] = 99
	expect(not R.valid(bad), "a row that does not total 15 is invalid")
	var bad2 := R.copy(st)
	bad2["b"][0][1] = 1
	bad2["b"][0][6] -= 1
	bad2["b"][1][24] = 1
	bad2["b"][1][13] -= 1
	expect(not R.valid(bad2), "both sides on the same point is invalid")
	var bad3 := R.copy(st)
	bad3["left"] = [9]
	expect(not R.valid(bad3), "a die of 9 is invalid")
	var bad4 := R.copy(st)
	bad4["turn"] = 3
	expect(not R.valid(bad4), "a turn of 3 is invalid")
	expect(not R.valid("nope") and not R.valid({}) and not R.valid(null), "non-states are invalid")
	var ended := R.end_turn(st)
	expect(ended["turn"] == 1 - int(st["turn"]) and ended["phase"] == "roll" and (ended["left"] as Array).is_empty(), "end_turn passes the dice")
	expect(R.valid(ended), "an ended turn is valid")


func _pip_count() -> void:
	var g := R.new_game(1)
	var start := R.pip_summary(g)
	expect(start == [167, 167], "a new game counts 167 pips each (%s)" % [start])
	var before := R.key(g)
	var mover: int = g["turn"]
	var played := false
	for s in R.legal(g):
		if int(s["to"]) >= 1:
			var after := R.apply_step(g, s)
			var pa := R.pip_summary(after)
			expect(pa[mover] == start[mover] - int(s["die"]), "a step of %d drops the mover's pips by exactly %d (%d to %d)" % [s["die"], s["die"], start[mover], pa[mover]])
			played = true
			break
	expect(played, "the opening position has a step onto the board")
	var bar := make({25: 1, 13: 2}, {}, [3, 5])
	expect(R.pip_summary(bar)[0] == 25 + 2 * 13, "a checker on the bar counts 25 pips (%d)" % R.pip_summary(bar)[0])
	var off := make({1: 1}, {}, [1])
	off["b"][0][0] = 14
	expect(R.pip_summary(off)[0] == 1, "borne-off checkers count no pips")
	var pre := R.copy(g)
	var pre_key := R.key(g)
	var _p := R.pip_summary(g)
	expect(R.key(g) == pre_key and R.key(pre) == pre_key and R.pip_summary(g) == start, "pip_summary does not change the state")
	expect(before == pre_key, "the state key is unchanged by reading pips")

# ── independent walk of every way to play the dice ─────────────────────────
func _brute(me: Array, opp: Array, left: Array, first: Dictionary, out: Dictionary, depth: int) -> void:
	var tried := false
	for d in R.uniq(left):
		for s in R.raw_steps(me, opp, [d]):
			tried = true
			var m2 := me.duplicate()
			var o2 := opp.duplicate()
			R.do_step(m2, o2, s)
			var l2 := left.duplicate()
			l2.erase(d)
			_brute(m2, o2, l2, first if depth > 0 else s, out, depth + 1)
	if not tried or left.is_empty():
		var k := str(first.get("from", -1)) + ">" + str(first.get("to", -1)) + ":" + str(first.get("die", -1))
		out[k] = maxi(int(out.get(k, 0)), depth)
		out["_max"] = maxi(int(out.get("_max", 0)), depth)


func _brute_legal(st: Dictionary) -> Dictionary:
	var out := {}
	var side: int = st["turn"]
	_brute(st["b"][side], st["b"][1 - side], st["left"], {}, out, 0)
	return out


func _brute_agreement_one(st: Dictionary, label: String) -> void:
	var legal := R.legal(st)
	var walk := _brute_legal(st)
	var mx: int = int(walk.get("_max", 0))
	var want := {}
	for k in walk:
		if k != "_max" and int(walk[k]) == mx and mx > 0:
			want[k] = true
	var left: Array = st["left"]
	if mx == 1 and left.size() == 2 and left[0] != left[1]:
		var big: int = maxi(left[0], left[1])
		var has_big := false
		for k in want:
			has_big = has_big or k.ends_with(":%d" % big)
		if has_big:
			for k in want.keys():
				if not k.ends_with(":%d" % big):
					want.erase(k)
	var got := {}
	for s in legal:
		got["%d>%d:%d" % [s["from"], s["to"], s["die"]]] = true
	expect(got.keys().size() == want.keys().size(), "%s: legal steps match the brute-force walk (got %s want %s)" % [label, got.keys(), want.keys()])
	for k in want:
		expect(got.has(k), "%s: %s is legal" % [label, k])


func _brute_force_agreement() -> void:
	# Positions taken from real games between the computer's levels, plus awkward hand-made ones.
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var tested := 0
	for number in range(1, 7):
		var st := R.new_game(number)
		var guard := 0
		while st["phase"] != "over" and guard < 120:
			guard += 1
			if st["phase"] == "roll":
				st = R.roll(st)
			if tested < 90:
				_brute_agreement_one(st, "game %d turn %d" % [number, guard])
				tested += 1
			var steps := AI.choose(st, rng.randi_range(0, 1))
			for s in steps:
				st = R.apply_step(st, s)
			if st["phase"] != "over":
				st = R.end_turn(st)
	expect(tested >= 60, "brute-force compared %d positions" % tested)
	_brute_agreement_one(make({12: 1}, {22: 2}, [5, 4]), "single larger")
	_brute_agreement_one(make({12: 1}, {18: 2, 22: 2}, [5, 4]), "single smaller")
	_brute_agreement_one(make({9: 1}, {19: 2}, [6, 3]), "ordered")
	_brute_agreement_one(make({25: 2, 13: 2}, {3: 2}, [3, 5]), "two on the bar")
	_brute_agreement_one(make({6: 2, 5: 2, 3: 2, 1: 2}, {}, [6, 2]), "bear off")
	_brute_agreement_one(make({6: 2, 5: 2, 3: 2, 1: 2}, {}, [4, 4, 4, 4]), "bear off doubles")
	_brute_agreement_one(make({10: 3}, {16: 2, 19: 2}, [3, 3, 3, 3]), "doubles blocked")


# ── the computer ────────────────────────────────────────────────────────────
func _play(levels: Array, number: int, max_turns: int = 800) -> Dictionary:
	var st := R.new_game(number)
	var turns := 0
	var bad := 0
	var slowest := 0
	while st["phase"] != "over" and turns < max_turns:
		turns += 1
		if st["phase"] == "roll":
			st = R.roll(st)
		var t0 := Time.get_ticks_msec()
		var steps := AI.choose(st, levels[st["turn"]])
		slowest = maxi(slowest, Time.get_ticks_msec() - t0)
		for s in steps:
			if not R.is_legal(st, s):
				bad += 1
			st = R.apply_step(st, s)
		if st["phase"] != "over":
			if not R.legal(st).is_empty():
				bad += 1
			if not R.valid(st):
				bad += 1
			st = R.end_turn(st)
	return {"st": st, "turns": turns, "bad": bad, "slowest": slowest}


func _computer() -> void:
	AI.budget_ms = 80
	for pair in [[0, 0], [1, 1], [2, 2], [0, 1], [1, 2], [2, 0]]:
		var r := _play(pair, 100 + pair[0] * 10 + pair[1])
		expect(r["st"]["phase"] == "over", "levels %s finish a game (%d turns)" % [pair, r["turns"]])
		expect(r["bad"] == 0, "levels %s play only legal steps and use every die they can (%d problems)" % [pair, r["bad"]])
		expect(R.valid(r["st"]), "levels %s end in a valid state" % [pair])
	# Medium should beat random play most of the time.
	var med_wins := 0
	var games := 16
	for i in games:
		var levels := [1, 0] if i % 2 == 0 else [0, 1]
		var r := _play(levels, 500 + i)
		var w: int = int(r["st"]["winner"])
		if levels[w] == 1:
			med_wins += 1
	print("medium beat easy %d of %d" % [med_wins, games])
	expect(med_wins >= int(games * 0.75), "medium beats easy in at least 75%% of games (%d of %d)" % [med_wins, games])
	# Hard answers within a phone-friendly time at its full budget.
	AI.budget_ms = 450
	var slow := 0
	for number in [3, 8, 14, 21]:
		var st := R.new_game(number)
		st = R.end_turn(st) if st["turn"] == 0 else st
		for roll in [[3, 3], [6, 5], [4, 4], [2, 1], [6, 6]]:
			var probe := R.with_roll(st, roll[0], roll[1])
			var t0 := Time.get_ticks_msec()
			var steps := AI.choose(probe, 2)
			slow = maxi(slow, Time.get_ticks_msec() - t0)
			expect(not steps.is_empty(), "hard plays roll %s" % [roll])
	print("hard slowest opening reply %d ms" % slow)
	expect(slow < 1000, "hard answers in under a second (%d ms)" % slow)
	# The hint is legal and explains itself.
	var hs := R.new_game(2)
	var h := AI.hint(hs)
	expect(not h.is_empty() and R.is_legal(hs, h) and str(h["why"]).length() > 10, "the hint names a legal step with a reason")
