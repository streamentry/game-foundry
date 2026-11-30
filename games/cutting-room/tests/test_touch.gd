extends SceneTree
## Touch checks through the real input path (Input.parse_input_event): a swipe
## that starts on the board moves the board and never scrolls the page; a drag
## that starts outside the board does not move the board.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const SWIPE: float = 140.0
var checks: int = 0
var failures: int = 0
var page_events: int = 0


func _count_page_event(_event: InputEvent) -> void:
	page_events += 1


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(30.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Touch test watchdog: the input check did not finish")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	app.qa_reset(777)
	# Make the page taller than the screen so the root ScrollContainer can scroll.
	app.page.custom_minimum_size = Vector2(0, 1600)
	await process_frame
	await process_frame
	app.scroll_root.scroll_vertical = 0
	expect(app.scroll_root.get_v_scroll_bar().max_value > app.scroll_root.size.y, "the page is scrollable for this test")
	# Every GUI event the page ScrollContainer receives is counted here.
	app.scroll_root.gui_input.connect(_count_page_event)

	var centre: Vector2 = _window(app, app.tray.get_global_rect().get_center())
	var down: String = _legal(app.game)
	expect(down != "", "the test board has a legal move")
	var moves: int = int(app.game["moves"])
	page_events = 0
	await _drag(app, centre, _vector(down) * SWIPE)
	expect(int(app.game["moves"]) == moves + 1, "a 140 px touch swipe on the board moves the board (%s)" % down)
	expect(app.scroll_root.scroll_vertical == 0, "a board swipe does not scroll the page")
	expect(page_events == 0, "a board swipe never reaches the page ScrollContainer, got %d events" % page_events)

	var across: String = _legal(app.game)
	expect(across != "", "a legal move remains for the second swipe")
	moves = int(app.game["moves"])
	page_events = 0
	await _drag(app, centre, _vector(across) * SWIPE)
	expect(int(app.game["moves"]) == moves + 1, "a 140 px touch swipe across the board moves the board (%s)" % across)
	expect(app.scroll_root.scroll_vertical == 0, "a sideways board swipe does not scroll the page")
	expect(page_events == 0, "a sideways board swipe never reaches the page ScrollContainer, got %d events" % page_events)

	# A drag that starts outside the board must not move the board.
	var outside: Vector2 = _window(app, app.status_label.get_global_rect().get_center())
	var start_outside: bool = not app.tray.get_global_rect().has_point(app.status_label.get_global_rect().get_center())
	expect(start_outside, "the probe point lies outside the board")
	moves = int(app.game["moves"])
	var board_before: Array = app.game["board"].duplicate()
	page_events = 0
	await _drag(app, outside, Vector2(0, SWIPE))
	expect(int(app.game["moves"]) == moves and app.game["board"] == board_before, "a drag that starts outside the board does not move it")
	expect(page_events > 0, "control: a drag outside the board does reach the page, so the counter is live")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Touch: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## Canvas point to window point, the coordinates injected events use.
func _window(app, canvas: Vector2) -> Vector2:
	return app.get_viewport().get_final_transform() * canvas


## Touch press at start, four drags along the offset, release at the end.
func _drag(app, start: Vector2, offset: Vector2) -> void:
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = start
	Input.parse_input_event(press)
	await process_frame
	for i in range(1, 5):
		var move := InputEventScreenDrag.new()
		move.index = 0
		move.position = start + offset * (float(i) / 4.0)
		move.relative = offset / 4.0
		Input.parse_input_event(move)
		await process_frame
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = start + offset
	Input.parse_input_event(release)
	await process_frame
	await process_frame


func _vector(direction: String) -> Vector2:
	match direction:
		"left":
			return Vector2(-1, 0)
		"right":
			return Vector2(1, 0)
		"up":
			return Vector2(0, -1)
	return Vector2(0, 1)


func _legal(state: Dictionary) -> String:
	for candidate in Rules.DIRECTIONS:
		if bool(Rules.apply_move(state, str(candidate))["changed"]):
			return str(candidate)
	return ""
