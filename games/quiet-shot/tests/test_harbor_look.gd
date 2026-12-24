extends SceneTree
## The harbour look: every chapter has its light, all five are used in order, and the drawn
## shot lights a lantern only when the ball reaches it. The result itself is final at once.
const Look = preload("res://scripts/harbor_look.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Factory = preload("res://scripts/board_factory.gd")
const Rules = preload("res://scripts/ray_rules.gd")
const ShotBoard = preload("res://scripts/shot_board.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


## Fire once is on the first screen at real phone and tablet shapes, and every ending has a way on.
func _check_screen() -> void:
	for size in [Vector2i(414, 896), Vector2i(504, 896), Vector2i(672, 896), Vector2i(414, 736)]:
		root.size = size
		root.content_scale_size = size
		var app = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		app.motion.reduced_motion = true
		for i in 8:
			await process_frame
		var bottom: float = app.fire_button.get_global_rect().end.y
		expect(bottom <= float(size.y) or app.board.custom_minimum_size.y <= 352.0, "%s: Fire once ends at %d" % [str(size), int(bottom)])
		if size == Vector2i(414, 896):
			app.Progress.set_level(app.state, Factory.COUNT - 1)
			app._load_level()
			app._set_angle(Factory.authored_angle(Factory.COUNT - 1))
			app._fire()
			expect(app.result["won"] and app.onward_button.text == "Today's board", "the last board leads to Today's board")
			app._onward()
			expect(app._in_daily(), "Today's board opens from the last board")
			app._set_angle(Factory.authored_angle(int(app.state["level"])))
			app._fire()
			expect(app.result["won"] and app.onward_button.text == "Back to my boards", "a solved daily leads back")
			app._onward()
			expect(not app._in_daily(), "back to the journey")
		app.queue_free()
		await process_frame
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))


func _run() -> void:
	var seen: Array[int] = []
	var last := 0
	for chapter in range(Chapters.NAMES.size()):
		var phase := Look.phase_of(chapter)
		expect(phase >= last, "chapter %d never goes back in time" % (chapter + 1))
		last = phase
		if not seen.has(phase):
			seen.append(phase)
	expect(seen == [0, 1, 2, 3, 4], "all five lights are used: %s" % str(seen))
	for phase in range(5):
		expect(Look.water(phase) != null and Look.scene(phase) != null, "light %d has water and a scene" % phase)

	var board = ShotBoard.new()
	board.size = Vector2(360, 360)
	root.add_child(board)
	await process_frame
	for index in range(12):
		var level: Dictionary = Factory.make(index)
		var result: Dictionary = Rules.simulate(level, Factory.authored_angle(index))
		board.set_board(level, Factory.authored_angle(index))
		board.show_result(result)
		expect(board.travel == 1.0, "board %d: without animation the shot is complete" % (index + 1))
		expect(board.travelled_path() == PackedVector2Array(result["path"]), "board %d: complete path is the real path" % (index + 1))
		board._set_travel(0.0)
		var lit_at_start := 0
		var before := 0
		for step in range(11):
			board._set_travel(float(step) / 10.0)
			var lit := 0
			for target in level["targets"]:
				if board.reached(target, board.travelled_path()):
					lit += 1
			if step == 0:
				lit_at_start = lit
			expect(lit >= before, "board %d: a lit lantern stays lit" % (index + 1))
			before = lit
		expect(lit_at_start == 0, "board %d: nothing is lit before the ball moves" % (index + 1))
		expect(before == level["targets"].size(), "board %d: every lantern is lit at the end" % (index + 1))

	var solved: Dictionary = Rules.simulate(Factory.make(0), Factory.authored_angle(0))
	board.set_board(Factory.make(0), Factory.authored_angle(0))
	board.show_result(solved, true)
	expect(board.is_lit() and board.travel < 1.0, "the result is final while the ball still travels")
	board.reset_result()
	expect(board.travel == 1.0 and board.ghost_path.size() == (solved["path"] as PackedVector2Array).size(),
		"retry during the flight keeps the whole path as the ghost")
	board.queue_free()
	await process_frame
	await _check_screen()
	print("harbor look checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
