extends SceneTree
## Every shipped Dots and Operators board: valid, finished by logic alone, one answer by search,
## no repeats or mirrored copies, ordered by tier; boards after 60 are the same every time.
## dev/pick_modes.py --verify proves the shipped files again with a solver that shares no code.
const R = preload("res://scripts/rules.gd")
const C = preload("res://scripts/clues.gd")
const CL = preload("res://scripts/clue_logic.gd")
const CS = preload("res://scripts/clue_solver.gd")
const CG = preload("res://scripts/clue_generator.gd")
const M = preload("res://scripts/modes.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Replays each dots board and re-derives every "only one lit square" reason from the borders of
## the lit squares alone, without the game's candidate code.
func _reasons(p: Dictionary, tag: String) -> int:
	var vals := C.start_values(p)
	var seen := 0
	while not R.is_full(vals):
		var s := CL.step(p, vals, 2)
		if s["kind"] == "hidden_clue":
			seen += 1
			var fits: Array = s["marks"].filter(func(c: int) -> bool: return int(vals[c]) == 0 and _can(p, vals, c, s["digit"]))
			expect(fits == [s["cell"]], "%s: the reason given for %d is enough (%s)" % [tag, s["digit"], fits])
		vals[s["cell"]] = s["digit"]
	return seen


func _free(vals: Array, c: int, d: int) -> bool:
	for q in 81:
		if q != c and int(vals[q]) == d and (q / 9 == c / 9 or q % 9 == c % 9 or R.box(q) == R.box(c)):
			return false
	return true


func _border(link: Array, a: int, b: int) -> bool:
	var white := absi(a - b) == 1
	var black := a == 2 * b or b == 2 * a
	return [not white and not black, white, black][link[1]]


## Can `c` hold `d`, given the numbers beside it and what each empty neighbour could still be?
func _can(p: Dictionary, vals: Array, c: int, d: int) -> bool:
	if not _free(vals, c, d):
		return false
	for link in p["links"][c]:
		var n: int = link[0]
		if int(vals[n]) != 0:
			if not _border(link, d, int(vals[n])):
				return false
			continue
		var some := false
		for e in range(1, 10):
			if e == d or not _border(link, d, e) or not _free(vals, n, e):
				continue
			var ok := true
			for far in p["links"][n]:
				if int(vals[far[0]]) != 0 and not _border(far, e, int(vals[far[0]])):
					ok = false
			some = some or ok
		if not some:
			return false
	return true


func _initialize() -> void:
	var reasons := 0
	for n in M.COUNT:
		reasons += _reasons(M.baked("dots")[n], "dots board %d" % (n + 1))
	expect(reasons > 20, "the reasons were really checked")
	print("dots 'only one lit square' reasons checked: %d" % reasons)
	var grids := {}
	for m in ["dots", "ops"]:
		var list := M.baked(m)
		expect(list.size() == M.COUNT, "%s ships %d boards" % [m, list.size()])
		var deep := [0.0, 0.0, 0.0]
		for n in range(1, list.size() + 1):
			var p: Dictionary = list[n - 1]
			var tag := "%s board %d" % [m, n]
			expect(C.valid(p) and p["diff"] == M.diff_of(m, n), tag + " is valid and in its tier")
			var prof := CL.profile(p)
			expect(not prof.is_empty(), tag + " is finished by logic alone")
			if not prof.is_empty():
				deep[p["diff"]] += float(prof[1] + 3 * prof[2])
			var solver := CS.new()
			var found := solver.solve(p, 2, 50000)
			expect(found.size() == 1 and found[0] == p["solution"], tag + " has one answer")
			var key := _shape(p["solution"])
			expect(not grids.has(key), tag + " is not a mirrored or renumbered copy of " + str(grids.get(key)))
			grids[key] = tag
		var per := [deep[0] / 18.0, deep[1] / 18.0, deep[2] / 24.0]
		print("%s reasoning per board, Easy to Hard: %s" % [m, per])
		expect(per[2] > per[1] and per[1] > per[0], "%s gets harder tier by tier" % m)
		for n in [61, 62, 75, 118]:
			var a := CG.make(m, M.SEED + n, M.diff_of(m, n))
			expect(not a.is_empty() and a == CG.make(m, M.SEED + n, M.diff_of(m, n)) and M.puzzle(m, n) == a, "%s board %d is dealt the same every time" % [m, n])
	print("mode boards checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Smallest form of a grid over the 8 turns and mirrors, with digits renumbered by first use.
func _shape(sol: Array) -> String:
	var best := ""
	for t in 8:
		var names := {}
		var s := ""
		for i in 81:
			var r := i / 9
			var c := i % 9
			for _k in t % 4:
				var x := r
				r = c
				c = 8 - x
			if t >= 4:
				c = 8 - c
			var d: int = sol[r * 9 + c]
			if not names.has(d):
				names[d] = str(names.size() + 1)
			s += names[d]
		if best == "" or s < best:
			best = s
	return best
