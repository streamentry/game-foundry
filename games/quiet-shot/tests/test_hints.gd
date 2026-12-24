extends SceneTree
## Quiet Shot hints: every board can be finished by hints alone (each reveal is one
## aim step toward the working angle), hints never report a mistake because there
## are no wrong marks, and the real scene's Hint button nudges first, reveals second,
## the aim buttons can take a reveal back, and the solve message notes the hints used.
const Factory = preload("res://scripts/board_factory.gd")
const Rules = preload("res://scripts/ray_rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Progress = preload("res://scripts/progress.gd")
const MAX_AIM_STEP := 5.0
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
		push_error("hint test watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	HintLog.clear_all()
	DailyBoard.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
	_clean()
	var start_angle: float = float(Progress.fresh()["angle"])
	# Pure: hints alone finish every board, one aim step per reveal.
	for index in range(Factory.COUNT):
		var level := Factory.make(index)
		var solution := Factory.authored_angle(index)
		var angle := start_angle
		var reveals := 0
		var ok := true
		while reveals <= int(absf(solution - start_angle)) + 2:
			var hint := Hints.next_hint(level, angle, solution)
			if hint["kind"] == "none":
				break
			var moved := absf(float(hint["value"]) - angle)
			if hint["kind"] != "reveal" or moved <= 0.0 or moved > MAX_AIM_STEP \
					or absf(float(hint["value"]) - solution) >= absf(angle - solution) \
					or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
				ok = false
				break
			angle = float(hint["value"])
			reveals += 1
		expect(ok and bool(Rules.simulate(level, angle)["won"]),
			"board %d: hints alone reach a winning aim" % (index + 1))
		expect(reveals <= int(ceil(absf(solution - start_angle))) + 1,
			"board %d: reveals not more than aim steps needed (%d)" % [index + 1, reveals])

	# Pure: no wrong marks, so a missed aim is never a "mistake".
	var sample := Factory.make(0)
	for angle in [-85.0, -60.0, -45.0, -20.0]:
		var hint := Hints.next_hint(sample, angle, Factory.authored_angle(0))
		expect(hint["kind"] != "mistake", "a missed aim at %.0f is not a mistake" % angle)
	expect(Hints.next_hint(sample, Factory.authored_angle(0), Factory.authored_angle(0))["kind"] == "none",
		"an aim that clears the board gets no further hint")

	# Pure: the nudge says which way to turn.
	var toward_right := Hints.next_hint(sample, -60.0, -40.0)
	expect(str(toward_right["text"]).contains("further right"), "turn right when the working angle is flatter")
	var toward_left := Hints.next_hint(sample, -25.0, -60.0)
	expect(str(toward_left["text"]).contains("further left"), "turn left when the working angle is steeper")

	# Scene: nudge, reveal, aim buttons take the reveal back, repeated hints, fire.
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame
	var buttons := scene.find_children("*", "Button", true, false).filter(
		func(b: Button) -> bool: return b.text == "Hint")
	expect(buttons.size() == 1, "one Hint button")
	if buttons.size() == 1:
		var hint_button: Button = buttons[0]
		expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")
		var start: float = float(scene.state["angle"])
		hint_button.pressed.emit()
		expect(float(scene.state["angle"]) == start, "first press only shows which way to turn")
		expect(scene.status.text.begins_with("Aim a little further"), "first press explains the turn")
		hint_button.pressed.emit()
		var moved: float = float(scene.state["angle"]) - start
		expect(absf(moved) > 0.0 and absf(moved) <= MAX_AIM_STEP, "second press moves the aim one step (%.2f)" % moved)
		expect(HintLog.used("0") == 1, "the reveal is counted")
		scene._turn(-moved)
		expect(absf(float(scene.state["angle"]) - start) < 0.000001, "the aim buttons take the reveal back")
		for i in range(60):
			if Rules.simulate(scene.current, float(scene.state["angle"]))["won"]:
				break
			hint_button.pressed.emit()
			hint_button.pressed.emit()
		expect(Rules.simulate(scene.current, float(scene.state["angle"]))["won"],
			"pressing Hint can bring the aim to a winning angle")
		expect(not hint_button.disabled, "Hint stays available before the shot")
		scene.motion.reduced_motion = true  # the shot lands at once
		scene._fire()
		expect(bool(scene.result["won"]), "firing after hints clears the board")
		expect(scene.status.text.contains("Solved with"), "the solve message notes hints used")
		expect(hint_button.disabled, "Hint is off once the board is solved")
	scene.queue_free()
	await process_frame
	_clean()
	print("Quiet Shot hints: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
