extends SceneTree
## Shot notebook: capped at LIMIT, newest last, immutable input, signed angles, deterministic text.
const ShotLog = preload("res://scripts/shot_log.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(30.0)
	watchdog.timeout.connect(func() -> void:
		push_error("shot log test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	# Cap and order: four adds keep the newest three, newest last.
	var log: Array = []
	for i in range(4):
		log = ShotLog.add(log, -40.0 - float(i), i, 3)
	expect(log.size() == ShotLog.LIMIT, "the log keeps only the last %d shots" % ShotLog.LIMIT)
	expect(int(log[0]["angle"]) == -41 and int(log[-1]["angle"]) == -43,
		"the oldest shot is dropped and the newest is last")
	expect(int(log[-1]["cleared"]) == 3 and int(log[-1]["total"]) == 3, "the newest entry keeps its counts")

	# Immutability: the input is not changed by add().
	var before: Array = ShotLog.add([], -42.0, 2, 3)
	var snapshot: Array = before.duplicate(true)
	var after: Array = ShotLog.add(before, -47.0, 1, 3)
	expect(before == snapshot, "add() does not change the input array")
	expect(before.size() == 1 and after.size() == 2, "add() returns a new array with one more entry")
	expect(after != before, "the returned array is a different object from the input")

	# Rounding: angles round to the nearest whole degree.
	expect(int(ShotLog.add([], -42.4, 0, 3)[0]["angle"]) == -42, "-42.4 rounds to -42")
	expect(int(ShotLog.add([], -42.6, 0, 3)[0]["angle"]) == -43, "-42.6 rounds to -43")

	# Text: empty, two entries, and determinism.
	expect(ShotLog.line([]) == "", "an empty log has no line")
	var two: Array = ShotLog.add(ShotLog.add([], -42.0, 2, 3), -47.0, 1, 3)
	expect(ShotLog.line(two) == "Earlier shots: -42° (2 of 3) · -47° (1 of 3)",
		"two shots read as a signed, separated line (got '%s')" % ShotLog.line(two))
	var again: Array = ShotLog.add(ShotLog.add([], -42.0, 2, 3), -47.0, 1, 3)
	expect(ShotLog.line(two) == ShotLog.line(again), "same inputs give the same line")
	expect(ShotLog.line(two) == ShotLog.line(two), "line() is repeatable on the same input")

	print("Shot log: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
