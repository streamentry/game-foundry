extends SceneTree
## L1/L2/L3/L5: 60 boards, the first 24 unchanged, each finishable on A and on B,
## no duplicates or mirror copies, new boards ordered by marble count.
const R = preload("res://scripts/rules.gd")
const ORIGINAL_24 = [384,352,135424,270464,34112,134400,268416,7552,140048,372736,4580,263112,858240,3556,393580,2955520,3555,660300,5048451,3565,467066,2429353,6556898,13082816]
var checks := 0
var failures := 0

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func mirror(mask: int, horizontal: bool) -> int:
	var out := 0
	for i in range(25):
		if R.has_peg(mask, i):
			var x := i % 5
			var y := floori(float(i) / 5.0)
			if horizontal:
				x = 4 - x
			else:
				y = 4 - y
			out |= 1 << (y * 5 + x)
	return out

func solves(mask: int, t: int) -> bool:
	var board := mask
	for _k in range(R.count(mask) - 1):
		var m: Vector2i = R.hint(board, t, {})
		if not R.legal(board, m.x, m.y):
			return false
		board = R.jump(board, m.x, m.y)
	return board == (1 << t)

func _initialize() -> void:
	expect(R.BOARDS.size() == 60, "60 boards")
	for i in range(ORIGINAL_24.size()):
		expect(R.BOARDS[i] == ORIGINAL_24[i], "board %d unchanged" % (i + 1))
	var seen := {}
	for i in range(R.BOARDS.size()):
		var mask: int = R.BOARDS[i]
		expect(mask > 0 and mask < (1 << 25), "board %d fits 5x5" % (i + 1))
		expect(not R.moves(mask).is_empty(), "board %d has a first move" % (i + 1))
		for t: int in R.TARGETS:
			expect(solves(mask, t), "board %d finishes on %s" % [i + 1, "A" if t == R.TARGETS[0] else "B"])
		expect(not seen.has(mask), "board %d is not a duplicate or mirror" % (i + 1))
		seen[mask] = true
		for h in [true, false]:
			var mm := mirror(mask, h)
			if mm != mask:
				expect(not seen.has(mm), "board %d mirror not already shipped" % (i + 1))
				seen[mm] = true
		if i >= 24:
			expect(R.count(mask) >= R.count(R.BOARDS[i - 1]), "board %d not fewer marbles than board %d" % [i + 1, i])
	print("test_levels: checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
