extends SceneTree
## Clear bloom checks: ring geometry, timing, reduce-motion still frame, easing,
## and a board smoke test that draws a cleared and a lost flight.

const Bloom = preload("res://scripts/bloom.gd")
const Rules = preload("res://scripts/breath_rules.gd")
const Board = preload("res://scripts/kite_board.gd")

const DT: float = 1.0 / 60.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_counts()
	_check_start()
	_check_monotonic()
	_check_end()
	_check_still()
	_check_done()
	_check_ease()
	await _check_board()
	print("Pneuma bloom: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_counts() -> void:
	for t in [-1.0, 0.0, 0.1, 0.45, 0.9, 5.0]:
		expect(Bloom.rings(t, false).size() == Bloom.RING_COUNT, "moving rings has RING_COUNT entries at %s" % str(t))
		expect(Bloom.rings(t, true).size() == Bloom.RING_COUNT, "still rings has RING_COUNT entries at %s" % str(t))


func _check_start() -> void:
	var rings: Array = Bloom.rings(0.0, false)
	expect(is_equal_approx(float(rings[0]["alpha"]), 1.0), "ring 0 is visible at elapsed 0")
	expect(is_equal_approx(float(rings[0]["radius"]), Bloom.START_RADIUS), "ring 0 starts at START_RADIUS")
	expect(float(rings[1]["alpha"]) == 0.0, "ring 1 is hidden at elapsed 0")
	expect(float(rings[2]["alpha"]) == 0.0, "ring 2 is hidden at elapsed 0")


func _check_monotonic() -> void:
	var prev: Array = Bloom.rings(0.0, false)
	var t: float = DT
	while t <= 1.2 + 0.0001:
		var cur: Array = Bloom.rings(t, false)
		for i in range(Bloom.RING_COUNT):
			var r0: float = float(prev[i]["radius"])
			var r1: float = float(cur[i]["radius"])
			expect(r1 >= r0 - 0.0001, "ring %d radius never decreases at %.3f" % [i, t])
			var was_started: bool = t - DT >= float(i) * Bloom.RING_DELAY
			if was_started:
				expect(float(cur[i]["alpha"]) <= float(prev[i]["alpha"]) + 0.0001, "ring %d alpha never increases after start at %.3f" % [i, t])
		prev = cur
		t += DT


func _check_end() -> void:
	for t in [Bloom.DURATION, 5.0]:
		var rings: Array = Bloom.rings(t, false)
		for i in range(Bloom.RING_COUNT):
			var end_radius: float = Bloom.START_RADIUS + Bloom.STEP_RADIUS * float(i + 1)
			expect(is_equal_approx(float(rings[i]["radius"]), end_radius), "ring %d reaches end radius at %s" % [i, str(t)])
			expect(float(rings[i]["alpha"]) == 0.0, "ring %d alpha is exactly 0 at %s" % [i, str(t)])


func _check_still() -> void:
	var a: Array = Bloom.rings(0.0, true)
	expect(a == Bloom.rings(0.3, true) and a == Bloom.rings(10.0, true), "still frame is identical at every elapsed time")
	for i in range(Bloom.RING_COUNT):
		var end_radius: float = Bloom.START_RADIUS + Bloom.STEP_RADIUS * float(i + 1)
		expect(is_equal_approx(float(a[i]["alpha"]), Bloom.STILL_ALPHA), "still ring %d uses STILL_ALPHA" % i)
		expect(is_equal_approx(float(a[i]["radius"]), end_radius), "still ring %d sits at its end radius" % i)


func _check_done() -> void:
	expect(not Bloom.done(0.5, false), "moving bloom is not done at 0.5")
	expect(Bloom.done(0.9, false), "moving bloom is done at 0.9")
	expect(Bloom.done(0.0, true), "still bloom is done at once")


func _check_ease() -> void:
	expect(Bloom.ease_out(0.0) == 0.0, "ease_out(0) is 0")
	expect(Bloom.ease_out(1.0) == 1.0, "ease_out(1) is 1")
	expect(Bloom.ease_out(-1.0) == 0.0, "ease_out(-1) clamps to 0")
	expect(Bloom.ease_out(2.0) == 1.0, "ease_out(2) clamps to 1")


func _check_board() -> void:
	var board: Control = Board.new()
	root.add_child(board)
	board.size = Vector2(400, 300)
	var won: Dictionary = Rules.new_flight(Rules.new_course(0), "normal", 1)
	won["status"] = "finished"
	won["gates_passed"] = won["course"]["gates"].size()
	board.show_flight(won, 0.5, false)
	board.set_bloom(0.3)
	expect(board.accessibility_name.ends_with("Course cleared."), "finished flight is described as cleared")
	await process_frame
	board.queue_redraw()
	await process_frame
	board.set_motion(false)
	board.set_bloom(0.0)
	await process_frame
	var lost: Dictionary = Rules.new_flight(Rules.new_course(0), "normal", 1)
	lost["status"] = "crashed"
	board.show_flight(lost, 0.5, false)
	expect(board.accessibility_name.ends_with("Run lost."), "crashed flight is described as lost")
	await process_frame
	board.queue_redraw()
	await process_frame
	board.queue_free()
