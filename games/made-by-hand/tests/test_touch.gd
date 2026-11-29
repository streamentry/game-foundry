extends SceneTree
## Touch check: a swipe that starts on the board moves tiles, and none of its
## touch, drag or mouse events reach the page's ScrollContainer, so the page never
## scrolls from a board gesture. A drag that starts outside the board does not
## move tiles. Headless builds do not drive touch-drag scrolling (it depends on the
## touchscreen hint), so the check counts events at the page instead. Controls:
## a wheel over the page scrolls it, and a drag outside the board does reach it.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const SWIPE_STEPS: int = 7
const TRAVEL: float = 140.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	call_deferred("_run")


func _scroll_of(app: Node) -> ScrollContainer:
	for child in app.get_children():
		if child is ScrollContainer:
			return child
	return null


## Sends press, drags along a straight path, and release through Input, one event
## per frame, like a finger on a device (Godot also emulates mouse events from
## touch on that path). Positions are window coordinates, converted from canvas.
func _gesture(from_canvas: Vector2, dir: Vector2) -> void:
	var xf: Transform2D = root.get_final_transform()
	var travel: Vector2 = dir * TRAVEL
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = xf * from_canvas
	Input.parse_input_event(touch)
	await process_frame
	for i in range(1, SWIPE_STEPS + 1):
		var at: Vector2 = from_canvas + travel * (float(i) / float(SWIPE_STEPS))
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = xf * at
		drag.relative = xf.basis_xform(travel / float(SWIPE_STEPS))
		Input.parse_input_event(drag)
		await process_frame
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = xf * (from_canvas + travel)
	Input.parse_input_event(release)
	await process_frame
	await process_frame


## Two real tiles, so a swipe down and a swipe right both change the board.
func _set_board(app: Node) -> void:
	var board: Array = Rules.empty_board()
	board[0] = Rules.make_tile("real", 1)
	board[5] = Rules.make_tile("real", 2)
	app.state["board"] = board
	app.state["over"] = false
	app.refresh()


func _marks_handled(event: InputEvent) -> bool:
	var viewport := SubViewport.new()
	root.add_child(viewport)
	var board = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(board)
	await process_frame
	board._on_board_input(event)
	var handled: bool = viewport.is_input_handled()
	viewport.queue_free()
	await process_frame
	return handled


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	var scroll: ScrollContainer = _scroll_of(app)
	expect(scroll != null, "the page has a root ScrollContainer")

	# Guard check, before any other input: a board touch, drag and left press are
	# marked handled, so they stop at the board and never reach the page. Each
	# event gets its own viewport so an earlier event cannot leave the flag set.
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	expect(await _marks_handled(touch), "a board touch press is marked handled")
	expect(await _marks_handled(InputEventScreenDrag.new()), "a board drag is marked handled")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	expect(await _marks_handled(press), "a board mouse press is marked handled")
	app.column.custom_minimum_size.y = 2000.0
	await process_frame
	await process_frame
	var max_scroll: float = scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page
	expect(max_scroll > 200.0, "the page is scrollable in this test (max %.0f)" % max_scroll)

	# Positive control on its own instance: a wheel over the page scrolls it, so the
	# scroll path is live. A separate instance keeps the wheel's GUI focus out of
	# the touch checks below.
	var wheel_app = packed.instantiate()
	root.add_child(wheel_app)
	await process_frame
	var wheel_scroll: ScrollContainer = _scroll_of(wheel_app)
	wheel_app.column.custom_minimum_size.y = 2000.0
	await process_frame
	await process_frame
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = root.get_final_transform() * wheel_app.column.get_child(0).get_global_rect().get_center()
	Input.parse_input_event(wheel)
	await process_frame
	await process_frame
	expect(wheel_scroll.scroll_vertical > 0, "control: the wheel scrolls the page (scroll %d)" % wheel_scroll.scroll_vertical)
	wheel_app.queue_free()
	await process_frame

	# From here the page is a spy: it counts touch, drag and mouse events that reach it.
	scroll.set_script(load("res://tests/spy_scroll.gd"))
	scroll.scroll_vertical = 0
	await process_frame
	await process_frame

	# Board swipe down: moves the tiles, page stays at the top.
	scroll.scroll_vertical = 0
	await process_frame
	await process_frame
	_set_board(app)
	var center: Vector2 = app.board_tray.get_global_rect().get_center()
	var moves_before: int = int(app.state["moves"])
	var board_before: String = JSON.stringify(app.state["board"])
	scroll.reached = 0
	await _gesture(center, Vector2(0, 1))
	expect(scroll.reached == 0, "no board touch or drag event reaches the page (%d did)" % scroll.reached)
	expect(int(app.state["moves"]) == moves_before + 1, "a board swipe down registers one move")
	expect(JSON.stringify(app.state["board"]) != board_before, "a board swipe down changes the board")
	expect(scroll.scroll_vertical == 0, "a board swipe down does not scroll the page (scroll %d)" % scroll.scroll_vertical)

	# Board swipe right: same guarantees on the other axis.
	scroll.scroll_vertical = 0
	_set_board(app)
	moves_before = int(app.state["moves"])
	scroll.reached = 0
	await _gesture(center, Vector2(1, 0))
	expect(scroll.reached == 0, "no board drag event reaches the page on a swipe right (%d did)" % scroll.reached)
	expect(int(app.state["moves"]) == moves_before + 1, "a board swipe right registers one move")
	expect(scroll.scroll_vertical == 0, "a board swipe right does not scroll the page")

	# A drag that starts outside the board never moves tiles.
	var header: Vector2 = app.column.get_child(0).get_global_rect().get_center()
	_set_board(app)
	moves_before = int(app.state["moves"])
	scroll.scroll_vertical = 0
	scroll.reached = 0
	await _gesture(header, Vector2(0, 1))
	expect(int(app.state["moves"]) == moves_before, "a drag that starts outside the board makes no move")
	expect(scroll.reached > 0, "control: a drag outside the board does reach the page (%d events)" % scroll.reached)

	app.queue_free()
	await process_frame
	_cleanup()
	print("Touch: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
