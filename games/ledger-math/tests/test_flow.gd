extends SceneTree
## Flow gate: after a number is written, the next selected square is always empty,
## shares a line with the last one when any such square is empty, and filling a page by
## following the selection visits every blank exactly once. The chime ladder rises.
const R = preload("res://scripts/rules.gd")
const Flow = preload("res://scripts/flow.gd")
const SEEDS := 40
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	for d in 3:
		for s in SEEDS:
			_walk(R.generate(d, 500 + s), d, s)
	_ladder()
	print("test_flow: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _lines_of(eqs: Array, cell: Array) -> Array:
	var out: Array = []
	for e in eqs.size():
		for c in eqs[e]["cells"]:
			if int(c[0]) == int(cell[0]) and int(c[1]) == int(cell[1]):
				out.append(e)
	return out


func _walk(p: Dictionary, d: int, s: int) -> void:
	var eqs := R.equations(p)
	var blanks: Array = p["blanks"]
	var assign: Array = []
	for b in blanks.size():
		assign.append(-1)
	var at := 0
	var visited := {}
	for step in blanks.size():
		expect(at >= 0 and int(assign[at]) == -1, "d%d s%d step %d selects an empty blank" % [d, s, step])
		if at < 0:
			return
		visited[at] = true
		assign[at] = step
		var nxt := Flow.next_blank(p, eqs, assign, at)
		if step == blanks.size() - 1:
			expect(nxt == -1, "d%d s%d a full page selects nothing" % [d, s])
			break
		# If some empty blank shares a line with `at`, the choice must too.
		var from_lines := _lines_of(eqs, blanks[at])
		var any_shared := false
		for b in blanks.size():
			if int(assign[b]) == -1:
				for e in _lines_of(eqs, blanks[b]):
					if from_lines.has(e):
						any_shared = true
		if any_shared and nxt >= 0:
			var shares := false
			for e in _lines_of(eqs, blanks[nxt]):
				if from_lines.has(e):
					shares = true
			expect(shares, "d%d s%d step %d prefers a blank on a shared line" % [d, s, step])
		at = nxt
	expect(visited.size() == blanks.size(), "d%d s%d following the selection visits every blank" % [d, s])


func _ladder() -> void:
	var last := 0.0
	for k in range(1, Flow.LADDER.size() + 1):
		var p := Flow.ladder_pitch(k)
		expect(p > last, "chime %d is higher than chime %d" % [k, k - 1])
		last = p
	expect(Flow.ladder_pitch(99) == Flow.LADDER[-1], "the ladder clamps at the top")
	expect(Flow.ladder_pitch(0) == Flow.LADDER[0], "the ladder clamps at the bottom")
