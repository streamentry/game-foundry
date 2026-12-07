extends SceneTree
## Reasoned hint steps: every step the deduction engine takes is sound on all 100
## boards (a placed star is in the solution, an excluded square is not), steps are
## deterministic, and a floor on how many boards it solves alone stops regressions.
const Factory = preload("res://scripts/level_factory.gd")
const Deduce = preload("res://scripts/deduce.gd")
## Measured with the current engine (5x5=10, 6x6=10, 7x7=7, 8x8=1 of 100).
const SOLVED_FLOOR := 28
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("deduce test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	var solved := 0
	var by_size := {5: 0, 6: 0, 7: 0, 8: 0}
	var unsound := 0
	for index in range(Factory.COUNT):
		var level := Factory.make(index)
		var solution := Factory.reference_stars(index)
		var size := int(level["size"])
		# Step by hand, checking every step against the reference solution.
		var stars: Array = []
		var excluded: Dictionary = {}
		var steps := 0
		while stars.size() < size:
			var step := Deduce.next_step(level, stars, excluded)
			if step.is_empty():
				break
			steps += 1
			if str(step["kind"]) == Deduce.PLACE:
				var cell := int(step["cells"][0])
				if not solution.has(cell) or excluded.has(cell):
					unsound += 1
				stars.append(cell)
			else:
				for cell in step["cells"]:
					if solution.has(int(cell)):
						unsound += 1
					excluded[int(cell)] = true
			if str(step["text"]).is_empty() or steps > 4 * size * size:
				unsound += 1
				break
		var complete := stars.size() == size
		if complete:
			solved += 1
			by_size[size] += 1
		var via_solve := Deduce.solve(level)
		expect(bool(via_solve["complete"]) == complete and int(via_solve["steps"]) == steps,
			"board %d: solve() matches the stepwise run" % (index + 1))
		for cell in via_solve["stars"]:
			expect(solution.has(int(cell)), "board %d: solve() places only solution stars" % (index + 1))

	expect(unsound == 0, "every deduction is sound on all boards (%d bad steps)" % unsound)
	print("DEDUCE solved=%d/100 by size: 5x5=%d 6x6=%d 7x7=%d 8x8=%d" % [
		solved, by_size[5], by_size[6], by_size[7], by_size[8]])
	expect(solved >= SOLVED_FLOOR, "deduction solves at least %d boards (got %d)" % [SOLVED_FLOOR, solved])

	# Deterministic: same input, same step, on a few boards.
	for index in [0, 40, 99]:
		var level := Factory.make(index)
		var first := Deduce.next_step(level, [], {})
		expect(first == Deduce.next_step(level, [], {}), "board %d: next_step is repeatable" % (index + 1))
		var again := Deduce.next_step(level, [], {})
		expect(again == first, "board %d: same input gives the same step" % (index + 1))

	# Fixture: board 1 with no stars has a forced step with a sentence for the player.
	var opening := Deduce.next_step(Factory.make(0), [], {})
	expect(not opening.is_empty(), "board 1 has a forced opening step")
	expect(not str(opening.get("text", "")).is_empty(), "the opening step has a non-empty text")

	print("deduce checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
