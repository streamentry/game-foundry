extends SceneTree
## Rules, hints and solver of the Dots and Operators modes (scripts/clues.gd, clue_logic.gd,
## clue_solver.gd): what each dot, gap and cage sign allows, damaged data, conflicts, and that
## every hint is true, names a rule and finishes a board without guessing.
const R = preload("res://scripts/rules.gd")
const C = preload("res://scripts/clues.gd")
const CL = preload("res://scripts/clue_logic.gd")
const CS = preload("res://scripts/clue_solver.gd")
const SOL := "534678912672195348198342567859761423426853791713924856961537284287419635345286179"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_dot_rules()
	_cage_sets()
	_damaged()
	_conflicts()
	_labels()
	_logic()
	print("clues checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _sol() -> Array:
	var out: Array = []
	for ch in SOL:
		out.append(int(ch))
	return out


func _dot_rules() -> void:
	for a in range(1, 10):
		for b in range(1, 10):
			var white := absi(a - b) == 1
			var black := a == 2 * b or b == 2 * a
			expect(C.fits(C.WHITE, a, b) == white, "white %d %d" % [a, b])
			expect(C.fits(C.BLACK, a, b) == black, "black %d %d" % [a, b])
			expect(C.fits(C.GAP, a, b) == (not white and not black), "no dot %d %d" % [a, b])
	var p := C.dots_puzzle(_sol(), [0, 40], 0, 7)
	expect(C.valid(p), "a dots board made from a real grid is valid")
	var edges := 0
	for i in 81:
		for link in p["links"][i]:
			edges += 1
			expect(C.fits(link[1], p["solution"][i], p["solution"][link[0]]), "every shown dot and gap agrees with the answer")
			var back := (p["links"][link[0]] as Array).filter(func(l: Array) -> bool: return l[0] == i)
			expect(back.size() == 1 and back[0][1] == link[1], "a dot reads the same from both squares")
	expect(edges == 288, "all 144 borders are judged (%d)" % edges)


func _cage_sets() -> void:
	# Brute force every sign, target and size against the definition.
	for size in [2, 3]:
		for op in ["+", "-", "x", "/"]:
			for target in range(1, 80):
				var got := {}
				for m in C.sets_for(op, target, size):
					got[m] = true
				for m in 512:
					if R.pop(m) != size:
						continue
					var d := R.digits_of(m)
					var want := false
					match op:
						"+": want = d.reduce(func(a: int, b: int) -> int: return a + b) == target
						"x": want = d.reduce(func(a: int, b: int) -> int: return a * b) == target
						"-": want = size == 2 and d[1] - d[0] == target
						"/": want = size == 2 and d[0] * target == d[1]
					if want != got.has(m):
						expect(false, "sets %d%s size %d digits %s" % [target, op, size, d])
				checks += 1
	expect(C.sets_for("", 7, 1) == [R.bit(7)], "a single square holds its number")


func _ops() -> Dictionary:
	# Dominoes along each row plus one single: 5 cages a row.
	var groups: Array = []
	for r in 9:
		for c in range(0, 8, 2):
			groups.append([r * 9 + c, r * 9 + c + 1])
		groups.append([r * 9 + 8])
	var ops: Array = []
	var sol := _sol()
	for g in groups:
		if (g as Array).size() == 1:
			ops.append("")
			continue
		var hi := maxi(sol[g[0]], sol[g[1]])
		var lo := mini(sol[g[0]], sol[g[1]])
		ops.append("/" if hi % lo == 0 else ("-" if groups.find(g) % 2 == 0 else "x"))
	return C.ops_puzzle(sol, groups, ops, 0, 1)


func _damaged() -> void:
	var p := _ops()
	expect(C.valid(p), "an operators board is valid")
	for change in [["sums", 0, 99], ["ops", 0, "?"], ["ops", 0, "/"], ["solution", 3, 5], ["cage", 0, 400]]:
		var q := p.duplicate(true)
		q[change[0]][change[1]] = change[2]
		if q != p:
			expect(not C.valid(q), "damaged %s is refused" % change[0])
	var d := C.dots_puzzle(_sol(), [0], 0, 7)
	d["givens"] = [81]
	expect(not C.valid(d), "a starting number off the board is refused")
	expect(not C.valid({}) and not C.valid({"mode": "dots"}) and not C.valid(null), "empty data is refused")


func _conflicts() -> void:
	var d := C.dots_puzzle(_sol(), [], 0, 7)
	var v := _sol()
	expect(C.conflicts(d, v).is_empty(), "the answer has no conflicts")
	v[0] = 9  # 9 beside 3 and above 6: dots at cell 0 no longer agree
	expect(C.conflicts(d, v).has(0), "a broken dot or repeat is found")
	var o := _ops()
	expect(C.conflicts(o, _sol()).is_empty(), "operators answer has no conflicts")


func _labels() -> void:
	expect(C.cage_text("-", 3) == "3−" and C.cage_text("x", 24) == "24×" and C.cage_text("/", 2) == "2÷", "cage labels use real signs")
	expect(C.cage_text("+", 9) == "9+" and C.cage_text("", 4) == "4", "sum and single labels")


func _logic() -> void:
	var all_but: Array = range(0, 81, 2)
	for p in [C.dots_puzzle(_sol(), all_but, 0, 7), _ops()]:
		var name: String = p["mode"]
		var vals := C.start_values(p)
		var stalled := false
		var tiers := {}
		while not R.is_full(vals):
			var s := CL.step(p, vals, 2)
			if s.is_empty():
				stalled = true
				break
			tiers[s["tier"]] = true
			expect(int(p["solution"][s["cell"]]) == s["digit"], "%s hint is true: %s" % [name, s["text"]])
			expect(str(s["text"]).length() > 12 and not str(s["text"]).contains("%"), "%s hint explains itself" % name)
			vals[s["cell"]] = s["digit"]
		var closed := CL.closure(p, C.start_values(p), 2)
		expect(R.is_full(closed) == not stalled, "%s: the fast check agrees with step by step hints" % name)
		if not stalled:
			var solver := CS.new()
			var found := solver.solve(p, 2, 50000)
			expect(found.size() == 1 and not solver.aborted and found[0] == p["solution"], "%s: logic finishing means one answer" % name)
	# With nothing to go on a dots board has many answers, and the solver says so.
	var open := CS.new()
	var blank := C.dots_puzzle(_sol(), [], 0, 7)
	for i in 81:
		for link in blank["links"][i]:
			link[1] = C.ANY
	expect(open.solve(blank, 2, 50000).size() == 2, "the solver reports a second answer when there is one")
