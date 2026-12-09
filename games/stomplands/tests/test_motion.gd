extends SceneTree
## Board motion: pulse fade, nudge, moment highlight, and Reduce motion in the real scene.
## Prints "Motion: N checks, M failures".
const Codes = preload("res://scripts/codes.gd")
const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/rules.gd")
const BoardView = preload("res://scripts/board_view.gd")
const SETTINGS_PATH: String = "user://stomplands_settings.json"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(20.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Motion test watchdog: the motion check did not finish")
	quit(1)


func cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func same_color(a: Color, b: Color) -> bool:
	return is_equal_approx(a.r, b.r) and is_equal_approx(a.g, b.g) and is_equal_approx(a.b, b.b) and is_equal_approx(a.a, b.a)


func _run() -> void:
	cleanup()
	await _check_board_alone()
	await _check_real_scene()
	cleanup()
	print("Motion: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_board_alone() -> void:
	var board: BoardView = BoardView.new()
	root.add_child(board)
	board.size = Vector2(352.0, 352.0)
	board.show_state(Rules.new_game(3))
	await process_frame

	# Pulse: starts dimmed, ends at white.
	board.pulse()
	expect(not same_color(board.modulate, Color.WHITE), "pulse dims the board at once")
	await create_timer(0.3).timeout
	expect(same_color(board.modulate, Color.WHITE), "pulse ends at WHITE after 0.3 s")
	expect(not board.is_animating(), "nothing is animating after the pulse ends")

	# Nudge left: the board moves left within 6 px, then returns exactly to zero.
	var start_position: Vector2 = board.position
	board.nudge("left")
	var min_x: float = 0.0
	var max_abs: float = 0.0
	for i in range(6):
		await process_frame
		min_x = minf(min_x, board.nudge_offset.x)
		max_abs = maxf(max_abs, board.nudge_offset.length())
	expect(min_x < 0.0, "nudge left moves the board left at some point (min x %.2f)" % min_x)
	expect(max_abs <= 6.0 + 0.001, "nudge stays within 6 px (max %.2f)" % max_abs)
	expect(board.is_animating(), "a nudge is animating while it runs")
	await create_timer(0.4).timeout
	expect(board.nudge_offset == Vector2.ZERO, "nudge ends exactly at zero offset")
	expect(board.position == start_position, "nudge never changes the board position")
	expect(not board.is_animating(), "nothing is animating after the nudge ends")

	# Unknown direction: no tween, no offset.
	board.nudge("bogus")
	expect(not board.is_animating(), "nudge with an unknown direction starts no tween")
	expect(board.nudge_offset == Vector2.ZERO, "nudge with an unknown direction leaves zero offset")

	# Moment highlight toggles.
	expect(not board.highlight_giant, "highlight is off by default")
	board.set_highlight(true)
	expect(board.highlight_giant, "set_highlight(true) turns the highlight on")
	board.set_highlight(false)
	expect(not board.highlight_giant, "set_highlight(false) turns the highlight off")

	root.remove_child(board)
	board.free()


func _check_real_scene() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "the main scene loads for motion checks")
	if packed == null:
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	# QA reset: never writes the save or the settings file.
	app.qa_reset(20261129)
	app.reduce_motion = true
	var moves_made: int = 0
	for i in range(12):
		var before: int = app.history.size()
		app._move(String(Codes.DIRS[i % Codes.DIRS.size()]))
		if app.history.size() > before:
			moves_made += 1
		await process_frame
		expect(same_color(app.board.modulate, Color.WHITE), "Reduce motion keeps the board at WHITE after move %d" % (i + 1))
		expect(not app.board.is_animating(), "Reduce motion starts no board animation after move %d" % (i + 1))
	expect(moves_made >= 3, "several moves changed the board in the real scene (got %d)" % moves_made)
	await create_timer(0.3).timeout
	expect(same_color(app.board.modulate, Color.WHITE), "the board stays WHITE after waiting under Reduce motion")
	app.queue_free()
	await process_frame
