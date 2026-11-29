extends SceneTree
## Real touch sequences through the root viewport. A board swipe moves the tiles and
## never scrolls the page; a drag that starts outside the board does not move them.
## Also checks that the debug autoplay is inert when QA_AUTOPLAY is absent.
## Run with:
##   godot --headless --path games/attention-span --script res://tests/test_touch.gd
const Rules = preload("res://scripts/rules.gd")
const Main = preload("res://scripts/main.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0
## Events that reached the page's ScrollContainer. A handled board gesture never gets here.
var page_hits: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func clip_at(index: int) -> Dictionary:
	var board: Array = []
	for i in 16:
		board.append(null)
	board[index] = {"kind": "tile", "tier": 1, "timer": 6}
	return {"rng": 4242, "pace": "gentle", "board": board, "score": 0, "moves": 0,
		"over": false}


func cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Main.AUTOPLAY_MARKER]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Pushes events through the root window, the same route as device input.
func send(events: Array) -> void:
	for ev: InputEvent in events:
		root.push_input(ev)


## Canvas position of a control's centre, converted to window pixels.
func window_point(control: Control) -> Vector2:
	return root.get_final_transform() * control.get_global_rect().get_center()


func _on_page_input(_event: InputEvent) -> void:
	page_hits += 1


func _run() -> void:
	cleanup()
	OS.set_environment("QA_AUTOPLAY", "")
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app: Node = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	# Make the page taller than the screen so any scroll would show up.
	app.page.custom_minimum_size = Vector2(0, 1400)
	await process_frame
	await process_frame
	app.scroll.scroll_vertical = 0
	var bar: VScrollBar = app.scroll.get_v_scroll_bar()
	expect(bar.max_value > 200.0, "the page is scrollable in the test (max %.0f)" % bar.max_value)
	app.scroll.gui_input.connect(_on_page_input)

	# 1. Touch swipe down on the board: the clip slides to the bottom-left cell.
	app.load_state(clip_at(0))
	await process_frame
	page_hits = 0
	send(Main.swipe_events(window_point(app.board_frame), "down"))
	await process_frame
	expect(page_hits == 0, "a board touch swipe never reaches the page (%d events)" % page_hits)
	expect(int(app.state["moves"]) == 1, "a touch swipe down on the board makes one move")
	expect(app.state["board"][12] != null, "the clip slides to the bottom of column 1")
	expect(app.scroll.scroll_vertical == 0, "a board touch swipe down does not scroll the page (scroll %d)" % app.scroll.scroll_vertical)

	# 2. Touch swipe right on the board.
	app.load_state(clip_at(0))
	await process_frame
	page_hits = 0
	send(Main.swipe_events(window_point(app.board_frame), "right"))
	await process_frame
	expect(page_hits == 0, "a board swipe right never reaches the page (%d events)" % page_hits)
	expect(int(app.state["moves"]) == 1 and app.state["board"][3] != null, "a touch swipe right makes one move")
	expect(app.scroll.scroll_vertical == 0, "a board touch swipe right does not scroll the page")

	# 3. Mouse events emulated from touch: same result.
	app.load_state(clip_at(0))
	await process_frame
	page_hits = 0
	send(Main.swipe_events(window_point(app.board_frame), "down", true))
	await process_frame
	expect(page_hits == 0, "an emulated-mouse board swipe never reaches the page (%d events)" % page_hits)
	expect(int(app.state["moves"]) == 1, "an emulated-mouse swipe down on the board makes one move")
	expect(app.scroll.scroll_vertical == 0, "an emulated-mouse board swipe does not scroll the page")

	# 4. A drag that starts outside the board (on the title) does not move tiles.
	app.load_state(clip_at(0))
	await process_frame
	var title: Control = app.score_label
	page_hits = 0
	send(Main.swipe_events(window_point(title), "down"))
	await process_frame
	expect(page_hits > 0, "a drag that starts outside the board reaches the page as usual")
	expect(int(app.state["moves"]) == 0, "a drag that starts outside the board does not move the tiles")
	expect(app.state["board"][0] != null, "the clip stays put after a drag outside the board")

	# 5. Control: a drag on the title scrolls the page, so the harness can detect scrolling.
	app.scroll.scroll_vertical = 0
	await process_frame
	send(Main.swipe_events(window_point(title), "up"))
	await process_frame
	await process_frame
	expect(app.scroll.scroll_vertical > 0 or page_hits > 0, "control: a drag on the title reaches the page scroller")

	# 6. Debug autoplay is inert when QA_AUTOPLAY is absent or not a positive integer.
	expect(app.autoplay_made == -1, "autoplay never started in the test scene")
	expect(not FileAccess.file_exists(Main.AUTOPLAY_MARKER), "no autoplay marker is written without QA_AUTOPLAY")
	expect(Main.autoplay_moves() == 0, "autoplay is off when QA_AUTOPLAY is unset")
	OS.set_environment("QA_AUTOPLAY", "3")
	expect(Main.autoplay_moves() == 3, "QA_AUTOPLAY=3 asks for three moves")
	OS.set_environment("QA_AUTOPLAY", "0")
	expect(Main.autoplay_moves() == 0, "QA_AUTOPLAY=0 is inert")
	OS.set_environment("QA_AUTOPLAY", "-2")
	expect(Main.autoplay_moves() == 0, "a negative QA_AUTOPLAY is inert")
	OS.set_environment("QA_AUTOPLAY", "lots")
	expect(Main.autoplay_moves() == 0, "a non-number QA_AUTOPLAY is inert")
	OS.set_environment("QA_AUTOPLAY", "")

	app.queue_free()
	await process_frame
	cleanup()
	print("Touch: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
