extends SceneTree
## Screen-reader board description: contents, aim, last shot, and no unformatted placeholders.
const Factory = preload("res://scripts/board_factory.gd")
const Rules = preload("res://scripts/ray_rules.gd")
const BoardText = preload("res://scripts/board_text.gd")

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
		push_error("board text test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	# Board 0 has no mirrors and three targets.
	var first := Factory.make(0)
	var first_text := BoardText.describe(first, Factory.authored_angle(0), {})
	expect(first_text.begins_with("3 lanterns, no mirrors."),
		"board 1 starts with its contents (got '%s')" % first_text)

	# Find one board with exactly one mirror and one with two or more.
	var one_index := -1
	var many_index := -1
	for i in range(Factory.COUNT):
		var count: int = Factory.make(i)["mirrors"].size()
		if count == 1 and one_index == -1:
			one_index = i
		if count >= 2 and many_index == -1:
			many_index = i
	expect(one_index != -1, "a board with exactly one mirror exists")
	expect(many_index != -1, "a board with two or more mirrors exists")
	if one_index != -1:
		var text := BoardText.describe(Factory.make(one_index), Factory.authored_angle(one_index), {})
		expect(text.contains(", 1 mirror."), "a single mirror reads '1 mirror'")
	if many_index != -1:
		var level := Factory.make(many_index)
		var count: int = level["mirrors"].size()
		var text := BoardText.describe(level, Factory.authored_angle(many_index), {})
		expect(text.contains(", %d mirrors." % count), "several mirrors read '%d mirrors'" % count)

	# No shot yet.
	var fresh := BoardText.describe(first, -42.0, {})
	expect(fresh.contains("Not fired yet."), "an empty result says not fired yet")

	# Every authored board: the solution is announced, and no placeholder leaks through.
	for i in range(Factory.COUNT):
		var level := Factory.make(i)
		var solved := BoardText.describe(level, Factory.authored_angle(i), Rules.simulate(level, Factory.authored_angle(i)))
		expect(solved.contains("Solved: every lantern is lit."),
			"board %d: winning shot is announced" % (i + 1))
		expect(solved.find("%") == -1, "board %d: no unformatted placeholder" % (i + 1))

	# A miss: find a shot that does not clear the board on board 0.
	var miss_result := {}
	var miss_angle := 0.0
	for angle in [-85.0, -60.0, -45.0, -20.0, -30.0]:
		var result := Rules.simulate(first, angle)
		if not bool(result["won"]):
			miss_result = result
			miss_angle = angle
			break
	expect(not miss_result.is_empty(), "a miss exists on board 1")
	if not miss_result.is_empty():
		var text := BoardText.describe(first, miss_angle, miss_result)
		expect(text.contains("Last shot cleared"), "a miss reports how many targets were cleared")
		var reflection_ok := text.contains("No reflections.") or text.contains("1 reflection.") \
			or text.contains("reflections.")
		expect(reflection_ok, "a miss ends with a reflection sentence")

	# Aim rounding.
	var aim := BoardText.describe(first, -41.6, {})
	expect(aim.contains("Aim -42 degrees."), "aim -41.6 reads 'Aim -42 degrees.'")

	print("Board text: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
