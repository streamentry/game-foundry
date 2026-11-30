extends SceneTree
## Board gestures never scroll the page. Real touch events go through the viewport:
## a press on the board, drags and a release must move the board and leave the scroll at 0.
## A drag that starts outside the board must not move the board.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")
const SWIPE_STEPS: int = 5
## Cell 0 holds tier 2 (low ring) and cell 18 holds tier 1 (high ring): down, left, right and up all change it.
const SETUP: Array = [2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0]
var checks: int = 0
var failures: int = 0
## Touch and drag events that reached the page's root ScrollContainer since the counter was last reset.
var page_touch_events: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Progress.remove_files()
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var page: ScrollContainer = app.page_scroll
	var margin: MarginContainer = null
	for child in page.get_children():
		if child is MarginContainer:
			margin = child
	expect(margin != null, "the page has a margin container under its scroll")
	margin.custom_minimum_size = Vector2(margin.custom_minimum_size.x, 2000.0)
	await process_frame
	await process_frame
	page.gui_input.connect(_count_page_touch)
	for dir in ["down", "right"]:
		_reset_board(app)
		page.scroll_vertical = 0
		await process_frame
		expect(bool(Rules.preview(app.state["cells"], dir)["changed"]), "%s changes the test board" % dir)
		var centre: Vector2 = _window_point(app, app.board.get_global_rect().get_center())
		var delta: Vector2 = BoardView.swipe_vector(dir)
		page_touch_events = 0
		var handled: Array = _push(BoardView.swipe_events(centre, delta, SWIPE_STEPS))
		await process_frame
		expect(int(app.state["moves"]) == 1, "a board %s swipe moves the board" % dir)
		expect(not handled.has(false), "every event of a board %s swipe is consumed by the board (%s)" % [dir, str(handled)])
		expect(page.scroll_vertical == 0, "a board %s swipe does not scroll the page (scroll %d)" % [dir, page.scroll_vertical])
		expect(page.scroll_horizontal == 0, "a board %s swipe does not scroll sideways" % dir)
		expect(page_touch_events == 0, "a board swipe never reaches the page ScrollContainer (%d events)" % page_touch_events)
	# A drag that starts outside the board (on the status line above it) must not move it.
	_reset_board(app)
	page.scroll_vertical = 0
	await process_frame
	var outside: Vector2 = _window_point(app, app.score_label.get_global_rect().get_center())
	page_touch_events = 0
	_push(BoardView.swipe_events(outside, Vector2(0.0, 140.0), SWIPE_STEPS))
	await process_frame
	expect(int(app.state["moves"]) == 0, "a drag that starts outside the board makes no move")
	# Control: a drag from outside the board does reach the page, so the board-swipe probe above is live.
	expect(page_touch_events > 0, "control: a drag that starts outside the board reaches the page ScrollContainer (%d events)" % page_touch_events)
	# The page is scrollable: a mouse wheel over the board (which the board does not consume) scrolls it.
	page.scroll_vertical = 0
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = _window_point(app, app.board.get_global_rect().get_center())
	_push([wheel])
	await process_frame
	await process_frame
	expect(page.scroll_vertical > 0, "the page scrolls from the wheel over the board (the page can scroll)")
	app.queue_free()
	await process_frame
	Progress.remove_files()
	print("Touch: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## Probe on the page ScrollContainer's gui_input: counts the touch and drag events that reach it.
func _count_page_touch(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		page_touch_events += 1


func _reset_board(app) -> void:
	app.state = Rules.state_from_cells(SETUP.duplicate(), 9)
	app.undo_stack.clear()
	app._refresh()


func _window_point(app, canvas_point: Vector2) -> Vector2:
	return app.get_viewport().get_final_transform() * canvas_point


## Pushes events through the viewport; returns, per event, whether something consumed it.
func _push(events: Array) -> Array:
	var handled: Array = []
	for ev in events:
		root.push_input(ev)
		handled.append(root.is_input_handled())
	return handled
