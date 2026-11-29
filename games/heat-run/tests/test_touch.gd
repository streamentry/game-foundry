extends SceneTree
## Touch on the board: a real touch sequence (press, drags, release) pushed into
## the viewport moves the board, and the root ScrollContainer never scrolls from
## it. A drag that starts outside the board does not move the board.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")
const DRAG_PX: float = 140.0
const DRAG_STEPS: int = 6
var checks: int = 0
var failures: int = 0
## Drag events that reached the page ScrollContainer since the last reset. Headless
## Godot never touch-scrolls the page, so this counter is what makes the check live.
var page_drags: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	Progress.delete_saved()
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app: Control = packed.instantiate()
	root.add_child(app)
	await process_frame
	var scroll: ScrollContainer = _root_scroll(app)
	expect(scroll != null, "main screen has a root ScrollContainer")
	if scroll == null:
		finish()
		return
	var margin: Control = scroll.get_child(0)
	margin.custom_minimum_size = Vector2(0, 1600)
	for i in range(3):
		await process_frame
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	expect(bar.max_value > 200.0, "the root scroll has room to scroll (max %.0f)" % bar.max_value)
	var board: BoardView = app.board
	scroll.gui_input.connect(_count_page_drag)

	# Control: the page does scroll for a wheel over it, so the scroll checks
	# below are not vacuous in this harness. (Headless Godot does not drive
	# ScrollContainer touch-drag scrolling, so drags are checked for consumption.)
	scroll.scroll_vertical = 0
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = root.get_final_transform() * Vector2(8, 300)
	root.push_input(wheel)
	await process_frame
	expect(scroll.scroll_vertical > 0, "control: a wheel over the page scrolls it (scroll %d)" % scroll.scroll_vertical)
	scroll.scroll_vertical = 0

	# Downward swipe on the board: moves, every event reaches the board, and the page does not scroll.
	app.game = _seeded_board(app.game)
	app._refresh(false)
	var before: int = int(app.game["moves"])
	var centre: Vector2 = board.get_global_rect().get_center()
	var seen: int = board.touch_events_seen
	page_drags = 0
	_gesture(app, centre, Vector2(0, 1))
	await process_frame
	expect(int(app.game["moves"]) == before + 1, "a downward touch swipe on the board moves it")
	expect(board.touch_events_seen - seen == DRAG_STEPS + 2, "the board receives the press, every drag and the release (%d)" % (board.touch_events_seen - seen))
	expect(scroll.scroll_vertical == 0, "a downward touch swipe on the board does not scroll the page (scroll %d)" % scroll.scroll_vertical)
	expect(page_drags == 0, "a board swipe never reaches the page ScrollContainer (%d events)" % page_drags)

	# Rightward swipe on the board, same check.
	scroll.scroll_vertical = 0
	app.game = _seeded_board(app.game)
	app._refresh(false)
	before = int(app.game["moves"])
	seen = board.touch_events_seen
	page_drags = 0
	_gesture(app, board.get_global_rect().get_center(), Vector2(1, 0))
	await process_frame
	expect(int(app.game["moves"]) == before + 1, "a rightward touch swipe on the board moves it")
	expect(board.touch_events_seen - seen == DRAG_STEPS + 2, "the board receives every rightward touch and drag event")
	expect(scroll.scroll_vertical == 0, "a rightward touch swipe on the board does not scroll the page")
	expect(page_drags == 0, "a board swipe never reaches the page ScrollContainer (%d events)" % page_drags)

	# A drag that starts outside the board never moves it.
	app.game = _seeded_board(app.game)
	app._refresh(false)
	before = int(app.game["moves"])
	var outside: Vector2 = Vector2(app.size.x * 0.5, 24.0)
	expect(not board.get_global_rect().has_point(outside), "the outside start point is off the board")
	page_drags = 0
	_gesture(app, outside, Vector2(0, 1))
	await process_frame
	expect(int(app.game["moves"]) == before, "a drag that starts outside the board does not move it")
	# Control: the same kind of drag from outside the board does reach the page, so the counter is live.
	expect(page_drags > 0, "control: a drag that starts outside the board reaches the page ScrollContainer (%d events)" % page_drags)

	# Sanity: the drag helper really reaches the board (a short drag does nothing).
	app.game = _seeded_board(app.game)
	app._refresh(false)
	before = int(app.game["moves"])
	_gesture(app, board.get_global_rect().get_center(), Vector2(0, 1), 20.0)
	await process_frame
	expect(int(app.game["moves"]) == before, "a short touch on the board is not a swipe")

	app.queue_free()
	await process_frame
	Progress.delete_saved()
	finish()


func _count_page_drag(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		page_drags += 1


func _root_scroll(app: Control) -> ScrollContainer:
	for child in app.get_children():
		if child is ScrollContainer:
			return child
	return null


## Board state where a swipe down and a swipe right both change something.
func _seeded_board(state: Dictionary) -> Dictionary:
	var next: Dictionary = state.duplicate(true)
	var cells: Array = []
	for i in range(16):
		cells.append(0)
	cells[1] = 1
	cells[6] = 2
	cells[11] = 1
	next["cells"] = cells
	next["history"] = []
	next["moves"] = 0
	next["score"] = 0
	next["over"] = false
	return next


## Touch press at start (canvas px), six drags of DRAG_PX along dir, release.
## Events go through the viewport's input path, as a finger would.
func _gesture(app: Control, start: Vector2, dir: Vector2, length: float = DRAG_PX) -> void:
	var to_window: Transform2D = root.get_final_transform()
	var unit: Vector2 = dir.normalized()
	var at: Vector2 = start - unit * length * 0.5
	var down: InputEventScreenTouch = InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = to_window * at
	root.push_input(down)
	var step: Vector2 = unit * length / float(DRAG_STEPS)
	for i in range(DRAG_STEPS):
		var next: Vector2 = at + step
		var drag: InputEventScreenDrag = InputEventScreenDrag.new()
		drag.index = 0
		drag.position = to_window * next
		drag.relative = to_window.basis_xform(step)
		drag.velocity = drag.relative * 60.0
		root.push_input(drag)
		at = next
	var up: InputEventScreenTouch = InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = to_window * at
	root.push_input(up)


func finish() -> void:
	print("Touch: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
