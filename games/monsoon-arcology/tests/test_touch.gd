extends SceneTree
## A swipe that starts on the board moves the board and never scrolls the page.
## A drag that starts outside the board does not move the board.
const Progress = preload("res://scripts/progress.gd")
const B = preload("res://tests/board_text.gd")
const MainScript = preload("res://scripts/main.gd")
const DOWN_BOARD: Array = ["1 . . .", ". . . .", ". . . .", ". . . ."]
var checks: int = 0
var failures: int = 0
## Touch and drag events that reach the page's root ScrollContainer.
var page_touches: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _count_page_touch(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		page_touches += 1


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(20.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Touch test watchdog: UI did not finish")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Plays one event list through the real input pipeline, one event per frame.
func _play(events: Array) -> void:
	for event in events:
		Input.parse_input_event(event)
		await process_frame
	await process_frame


func _to_window(app: Node) -> Transform2D:
	return app.get_viewport().get_final_transform()


func _reset_board(app: Node, rows: Array) -> void:
	app.game["grid"] = B.grid(rows)
	app.game["moves"] = 0
	app.game["over"] = false
	app.game["won"] = false
	app.history.clear()
	app._refresh([])
	app._hide_overlays()


func _run() -> void:
	_cleanup()
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	# Make the page scrollable so any leaked scroll would show up.
	app.column.custom_minimum_size = Vector2(0, 1400)
	await process_frame
	await process_frame
	var scroll: ScrollContainer = app.scroll_root
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	expect(bar.max_value > bar.page + 100.0, "page is scrollable for the test (max %.0f)" % bar.max_value)
	# Probe: every touch/drag event the page ScrollContainer receives is counted.
	scroll.gui_input.connect(_count_page_touch)

	var board_center: Vector2 = app.board_frame.get_global_rect().get_center()
	_reset_board(app, DOWN_BOARD)
	scroll.scroll_vertical = 0
	await process_frame
	page_touches = 0
	await _play(MainScript.swipe_events(board_center, Vector2(0, 140), 5, _to_window(app)))
	expect(int(app.game["moves"]) == 1, "a 140 px downward drag on the board moves the tiles")
	expect(scroll.scroll_vertical == 0, "a downward board drag does not scroll the page (scroll %d)" % scroll.scroll_vertical)
	expect(page_touches == 0, "a board swipe never reaches the page ScrollContainer (%d events)" % page_touches)

	_reset_board(app, DOWN_BOARD)
	scroll.scroll_vertical = 0
	await process_frame
	await _play(MainScript.swipe_events(board_center, Vector2(140, 0), 5, _to_window(app)))
	expect(int(app.game["moves"]) == 1, "a 140 px rightward drag on the board moves the tiles")
	expect(scroll.scroll_vertical == 0, "a rightward board drag does not scroll the page (scroll %d)" % scroll.scroll_vertical)

	_reset_board(app, DOWN_BOARD)
	scroll.scroll_vertical = 0
	await process_frame
	var outside: Vector2 = Vector2(40, 40)
	page_touches = 0
	await _play(MainScript.swipe_events(outside, Vector2(0, 140), 5, _to_window(app)))
	expect(int(app.game["moves"]) == 0, "a drag that starts outside the board does not move the board")
	# Control: the same kind of drag outside the board does reach the page, so the probe is live.
	expect(page_touches > 0, "control: a drag that starts outside the board reaches the page ScrollContainer (%d events)" % page_touches)
	# Handling marks: the board marks its own gesture events handled, so the page
	# never receives them. Checked on the scene's own _input with a fresh viewport flag.
	var viewport: Viewport = app.get_viewport()
	_reset_board(app, DOWN_BOARD)
	var gesture: Array = MainScript.swipe_events(board_center, Vector2(0, 140), 5)
	var all_handled: bool = true
	for event in gesture:
		app._input(event)
		all_handled = all_handled and viewport.is_input_handled()
	expect(all_handled, "every event of a board gesture is marked handled (%d events)" % gesture.size())
	app._swiping = false
	app._input(MainScript.swipe_events(outside, Vector2(0, 140), 1)[0])
	expect(not app._swiping, "a press outside the board does not start a board gesture, so the page keeps it")
	app._swiping = false
	await process_frame

	app.queue_free()
	await process_frame
	_cleanup()
	print("Touch: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
