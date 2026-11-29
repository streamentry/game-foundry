extends SceneTree
## Real touch sequences through the root viewport. A board swipe moves the city and
## never scrolls the page; a drag that starts outside the board does not move it.
## Also checks that the debug autoplay hook is inert without QA_AUTOPLAY.
## Prints "Touch: N checks, M failures".
const Rules = preload("res://scripts/rules.gd")
const Codes = preload("res://scripts/codes.gd")
const Main = preload("res://scripts/main.gd")
const Gesture = preload("res://scripts/gesture.gd")
const Progress = preload("res://scripts/progress.gd")
const Settings = preload("res://scripts/settings.gd")
var checks: int = 0
var failures: int = 0
## Touch and drag events that reached the page ScrollContainer since the last reset.
var page_events: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _count_page_event(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		page_events += 1


func _initialize() -> void:
	call_deferred("_run")


func one_hut_at(index: int) -> Array:
	var cells: Array = []
	cells.resize(Codes.CELLS)
	cells.fill(Codes.EMPTY)
	cells[index] = Codes.HUT
	return cells


func cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Settings.FILE_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Pushes events through the root window, the same route as device input.
func send(events: Array) -> void:
	for ev: InputEvent in events:
		root.push_input(ev)


func window_transform() -> Transform2D:
	return root.get_final_transform()


func _run() -> void:
	cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	# Make the page scrollable so any scroll would show up in scroll_vertical.
	app.scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	app.content.custom_minimum_size.y = 1400.0
	await process_frame
	await process_frame
	app.scroll.scroll_vertical = 0
	# Every touch and drag the page ScrollContainer receives is counted from here on.
	app.scroll.gui_input.connect(_count_page_event)

	app.state = Rules.custom(one_hut_at(0))
	app._refresh()
	await process_frame
	var board_center: Vector2 = app.board.get_global_rect().get_center()
	var moves_before: int = int(app.state["moves"])
	page_events = 0
	send(Gesture.swipe_events(board_center, "down", window_transform(), 5, true))
	await process_frame
	expect(int(app.state["moves"]) == moves_before + 1, "a touch swipe down on the board makes one move")
	expect(int((app.state["cells"] as Array)[4 * Codes.SIZE]) == Codes.HUT, "the Hut slides to the bottom row")
	expect(app.scroll.scroll_vertical == 0, "a board swipe down does not scroll the page (scroll %d)" % app.scroll.scroll_vertical)
	expect(page_events == 0, "a board swipe never reaches the page ScrollContainer (%d events)" % page_events)

	app.state = Rules.custom(one_hut_at(0))
	app._refresh()
	await process_frame
	board_center = app.board.get_global_rect().get_center()
	moves_before = int(app.state["moves"])
	page_events = 0
	send(Gesture.swipe_events(board_center, "right", window_transform(), 5, true))
	await process_frame
	expect(int(app.state["moves"]) == moves_before + 1, "a swipe right with emulated mouse events makes one move")
	expect(app.scroll.scroll_vertical == 0, "a board swipe right does not scroll the page")
	expect(page_events == 0, "a swipe right on the board never reaches the page ScrollContainer (%d events)" % page_events)

	app.state = Rules.custom(one_hut_at(0))
	app._refresh()
	await process_frame
	board_center = app.board.get_global_rect().get_center()
	page_events = 0
	send(Gesture.swipe_events(board_center, "down", window_transform(), 5, false))
	await process_frame
	expect(int(app.state["moves"]) == 1, "a touch-only swipe down also makes one move")
	expect(app.scroll.scroll_vertical == 0, "a touch-only board swipe does not scroll the page")
	expect(page_events == 0, "a touch-only board swipe never reaches the page ScrollContainer (%d events)" % page_events)

	app.state = Rules.custom(one_hut_at(0))
	app._refresh()
	await process_frame
	var outside: Vector2 = app.score_label.get_global_rect().get_center()
	page_events = 0
	send(Gesture.swipe_events(outside, "down", window_transform(), 5, true))
	await process_frame
	expect(int(app.state["moves"]) == 0, "a drag that starts outside the board does not move the city")
	expect(int((app.state["cells"] as Array)[0]) == Codes.HUT, "the Hut stays put after a drag outside the board")
	# Control: the same drag from outside the board does reach the page, so the probe is live.
	expect(page_events > 0, "control: a drag that starts outside the board reaches the page ScrollContainer (%d events)" % page_events)

	app.help_panel.visible = true
	app._refresh()
	app.state = Rules.custom(one_hut_at(0))
	app._refresh()
	await process_frame
	board_center = app.board.get_global_rect().get_center()
	send(Gesture.swipe_events(board_center, "right", window_transform(), 5, true))
	await process_frame
	expect(int(app.state["moves"]) == 0, "the board ignores swipes while How to play is open")
	app.help_panel.visible = false

	expect(Main.autoplay_moves() == 0, "the debug autoplay is off when QA_AUTOPLAY is unset")
	OS.set_environment("QA_AUTOPLAY", "3")
	expect(Main.autoplay_moves() == 3, "QA_AUTOPLAY=3 asks for three autoplay moves in a debug build")
	OS.set_environment("QA_AUTOPLAY", "0")
	expect(Main.autoplay_moves() == 0, "QA_AUTOPLAY=0 is inert")
	OS.set_environment("QA_AUTOPLAY", "-2")
	expect(Main.autoplay_moves() == 0, "a negative QA_AUTOPLAY is inert")
	OS.set_environment("QA_AUTOPLAY", "lots")
	expect(Main.autoplay_moves() == 0, "a non-numeric QA_AUTOPLAY is inert")
	OS.set_environment("QA_AUTOPLAY", "")

	app.queue_free()
	await process_frame
	cleanup()
	print("Touch: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
