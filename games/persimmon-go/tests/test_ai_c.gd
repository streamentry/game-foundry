extends "res://tests/test_ai.gd"
## The computer, part C: an eye space in a corner or side, living or dying, on all eight board
## symmetries and with colours swapped (steady and sharp, 5 seeds each); open ground that must not
## be passed; finished boards where every level passes; a cancel from another thread in the
## middle of a running search; hint kinds over 60 positions. Helpers come from test_ai.gd.
## Prints one final line: checks=N failures=M. Exit 1 on any failure.

const R_C = preload("res://scripts/rules.gd")
const AI_C = preload("res://scripts/ai.gd")

## Base eye space (top-left): white group with one eye space of three points (0,0)-(0,2). The
## vital point is (0,1), point 1. White to move: white lives there. Black to move: black kills.
const EYE_BLACK := [4, 13, 18, 19, 20, 21, 22, 40]
const EYE_WHITE := [3, 9, 10, 11, 12, 56, 60]
## Open ground: black wall on row 2, white on rows 0 and 1; six empty rows below the wall.
const OPEN_BLACK := [18, 19, 20, 21, 22, 23, 24, 25, 26]
const OPEN_WHITE := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 13, 15, 17]
## Living first: (symmetry, swap colours) with the owner of the eye space to move.
const LIVE_CASES := [[0, false], [3, true], [5, false], [6, true]]
## Killing: the same kinds of board with the owner not to move.
const KILL_CASES := [[1, false], [2, true], [4, false], [7, true]]
const TEST_THREADS := 8


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	test_eye_space_families()
	test_open_ground_is_not_passed()
	test_finished_boards_pass()
	test_cancel_mid_search()
	test_hint_kinds()
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------- boards on symmetries

## Rules point under symmetry s: bit 1 transposes, bit 2 flips rows, bit 4 flips columns.
@warning_ignore("integer_division")
func _map_point(p: int, s: int) -> int:
	var r: int = p / 9
	var c: int = p % 9
	if s & 1:
		var t := r
		r = c
		c = t
	if s & 2:
		r = 8 - r
	if s & 4:
		c = 8 - c
	return r * 9 + c


## A position on symmetry s; swap exchanges the colours and the side to move. The log is padded
## with passes so that no level may pass as an opening move.
func _state(black: Array, white: Array, turn: int, s: int, swap: bool) -> Dictionary:
	var bl := []
	var wh := []
	for p in black:
		bl.append(_map_point(p, s))
	for p in white:
		wh.append(_map_point(p, s))
	var t := turn
	if swap:
		var tmp := bl
		bl = wh
		wh = tmp
		t = 1 - turn
	var st := R_C.from_position(bl, wh, t)
	st["log"] = _padded()
	return st


func _padded() -> Array:
	var log := []
	for i in 24:
		log.append(R_C.PASS)
	return log


func _finished_board(s: int, swap: bool) -> Dictionary:
	var black := []
	var white := []
	for p in 81:
		var r: int = p / 9
		if r <= 4 and p != 1 and p != 3:
			black.append(p)
		elif r >= 5 and p != 73 and p != 75:
			white.append(p)
	return _state(black, white, 0, s, swap)


# ---------------------------------------------------------------- threaded choices

## Each job: [state, level, seed, playouts]. Returns the choices in the same order.
func _choose_jobs(jobs: Array) -> Array:
	var out := []
	for job in jobs:
		var rng := _rng(int(job[2]))
		out.append(AI_C.choose(job[0], String(job[1]), rng, AI_C.Search.new(), int(job[3])))
	return out


func _run_choices(jobs: Array) -> Array:
	var per := int(ceil(float(jobs.size()) / float(TEST_THREADS)))
	var threads := []
	for t in TEST_THREADS:
		var first := t * per
		var count := mini(per, jobs.size() - first)
		if count <= 0:
			continue
		var th := Thread.new()
		th.start(_choose_jobs.bind(jobs.slice(first, first + count)))
		threads.append(th)
	var out := []
	for th in threads:
		out.append_array(th.wait_to_finish())
	return out


# ---------------------------------------------------------------- checks

func test_eye_space_families() -> void:
	var jobs := []
	var wants := []
	for family in [[LIVE_CASES, "lives"], [KILL_CASES, "dies"]]:
		for case in family[0]:
			var st := _state(EYE_BLACK, EYE_WHITE, 1 if family[1] == "lives" else 0, int(case[0]), bool(case[1]))
			# Turn 1 is white to move in the base board: the owner moves when it lives.
			if family[1] == "lives":
				st = _state(EYE_BLACK, EYE_WHITE, 1, int(case[0]), bool(case[1]))
			else:
				st = _state(EYE_BLACK, EYE_WHITE, 0, int(case[0]), bool(case[1]))
			var want := _map_point(1, int(case[0]))
			for level in ["steady", "sharp"]:
				for seed_no in range(1, 6):
					var playouts := AI_C.SHARP_PLAYOUTS if level == "sharp" else 0
					jobs.append([st, level, seed_no, playouts])
					wants.append([family[1], level, want, int(case[0]), bool(case[1]), seed_no])
	var got := _run_choices(jobs)
	for i in jobs.size():
		var w: Array = wants[i]
		expect(int(got[i]) == int(w[2]), "%s %s on symmetry %d%s seed %d: want %d, got %d" % [w[1], w[0], w[3], " swapped" if w[4] else "", w[5], w[2], int(got[i])])
	print("eye-space families: %d choices checked" % jobs.size())


func test_open_ground_is_not_passed() -> void:
	var jobs := []
	for case in [[0, false], [2, true], [5, false]]:
		var st := _state(OPEN_BLACK, OPEN_WHITE, 1, int(case[0]), bool(case[1]))
		for seed_no in range(1, 6):
			jobs.append([st, "steady", seed_no, 0])
		jobs.append([st, "gentle", 1, 0])
		jobs.append([st, "sharp", 1, AI_C.SHARP_PLAYOUTS])
	var got := _run_choices(jobs)
	for i in jobs.size():
		var st: Dictionary = jobs[i][0]
		var p := int(got[i])
		expect(p != R_C.PASS and R_C.why_not(st, p) == "", "%s does not pass open ground (job %d chose %d)" % [jobs[i][1], i, p])


func test_finished_boards_pass() -> void:
	for case in [[0, false], [3, true], [6, false]]:
		var st := _finished_board(int(case[0]), bool(case[1]))
		for level in AI_C.LEVELS:
			var p := AI_C.choose(st, level, _rng(1), AI_C.Search.new(), 40)
			expect(p == R_C.PASS, "%s passes a finished board on symmetry %d (chose %d)" % [level, case[0], p])
	var st0 := _finished_board(0, false)
	st0["turn"] = 1
	expect(AI_C.choose(st0, "steady", _rng(2), AI_C.Search.new()) == R_C.PASS, "steady passes a finished board for white too")


func _search_job(st: Dictionary, search: AI_C.Search) -> int:
	return AI_C.choose(st, "sharp", _rng(1), search, 100000)


func test_cancel_mid_search() -> void:
	var st := _state(EYE_BLACK, EYE_WHITE, 0, 0, false)
	var search := AI_C.Search.new()
	var th := Thread.new()
	th.start(_search_job.bind(st, search))
	OS.delay_msec(300)
	var cancelled := Time.get_ticks_usec()
	search.cancel = true
	var p: int = th.wait_to_finish()
	var ms := (Time.get_ticks_usec() - cancelled) / 1000.0
	print("cancel: %d playouts before the cancel was seen, %.1f ms to return" % [search.playouts_done, ms])
	expect(ms < 50.0, "a search cancelled from another thread returns within 50 ms (%.1f ms)" % ms)
	expect(search.playouts_done > 0 and search.playouts_done < 100000, "the cancelled search had run some playouts and stopped early (%d)" % search.playouts_done)
	expect(R_C.why_not(st, p) == "", "the cancelled search returns a legal move (%d)" % p)


func test_hint_kinds() -> void:
	var search := AI_C.Search.new()
	var kinds := {}
	var slowest := 0
	var heads := [0, 2, 3, 4]
	for seed_no in 60:
		var st := R_C.new_game(heads[seed_no % 4])
		var rng := _rng(seed_no)
		var steps := 2 + (seed_no * 7) % 50
		for i in steps:
			if st["counting"]:
				break
			st = R_C.play(st, AI_C.choose(st, "steady", rng, search))
		if st["counting"]:
			continue
		var started := Time.get_ticks_msec()
		var h := AI_C.hint(st, search)
		slowest = maxi(slowest, Time.get_ticks_msec() - started)
		var p: int = h["p"]
		var kind := String(h["kind"])
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		expect(p == R_C.PASS or R_C.why_not(st, p) == "", "hint %d is legal (seed %d)" % [p, seed_no])
		expect(_kind_true(st, p, kind), "hint kind '%s' is true at %d (seed %d)" % [kind, p, seed_no])
		if kind == "look":
			expect(not _kind_true(st, p, "take") and not _kind_true(st, p, "save") and not _kind_true(st, p, "press"), "a look hint has no take, save or press (seed %d)" % seed_no)
	print("hint kinds over 60 positions: %s; slowest hint %d ms" % [str(kinds), slowest])


## Independent check of a hint kind on the board, following DESIGN.md's definitions.
func _kind_true(st: Dictionary, p: int, kind: String) -> bool:
	if kind == "pass":
		return p == R_C.PASS
	if p == R_C.PASS:
		return false
	var board: Array = st["board"]
	var own: int = int(st["turn"]) + 1
	var foe := 3 - own
	var after: Array = R_C.play(st, p)["board"]
	var breaths: int = (R_C.preview(st, p)["breaths"] as Array).size()
	match kind:
		"take":
			return (R_C.preview(st, p)["takes"] as Array).size() > 0
		"save":
			for n in R_C.neighbours(p):
				if board[n] == own and (R_C.group(board, n)["breaths"] as Array).size() == 1 and breaths >= 3:
					return true
			return false
		"press":
			for n in R_C.neighbours(p):
				if after[n] == foe and (R_C.group(after, n)["breaths"] as Array).size() == 1:
					return true
			return false
		"look":
			return true
	return false
