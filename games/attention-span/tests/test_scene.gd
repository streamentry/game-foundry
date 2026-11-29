extends SceneTree
## Headless UI checks: the scene builds, input paths reach the rules, and the
## settings wired in main.gd persist. Run with:
##   godot --headless --path games/attention-span --script res://tests/test_scene.gd
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Main = preload("res://scripts/main.gd")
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
	push_error("Scene test watchdog: UI playthrough did not exit; inspect preceding runtime error")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _tile(tier: int, timer: int = -1) -> Dictionary:
	var value: int = timer
	if value < 0:
		value = 4 if tier <= 3 else 0
	return {"kind": "tile", "tier": tier, "timer": value}


func _state(cells: Dictionary, pace: String = "standard") -> Dictionary:
	var board: Array = []
	for i in 16:
		board.append(null)
	for k in cells.keys():
		board[int(k)] = cells[k]
	return {"rng": 4242, "pace": pace, "board": board, "score": 0, "moves": 0,
		"over": not Rules.has_move(board, pace)}


func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	return ev


func _drag(app: Node, from: Vector2, to: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	app._on_board_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = to
	app._on_board_input(up)


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		quit(1)
		return
	var app: Node = packed.instantiate()
	root.add_child(app)
	await process_frame

	# Layout and accessibility basics.
	expect(app.board_view.cells.size() == 16, "board shows 16 cells")
	expect(app.arrow_buttons.size() == 4, "four on-screen arrow buttons exist")
	for b in app.arrow_buttons:
		expect(b.custom_minimum_size.x >= 48 and b.custom_minimum_size.y >= 48,
			"arrow button meets the 48 px minimum")
	expect(app.undo_button.disabled, "Undo is disabled with no history")
	expect(app.board_frame.get_combined_minimum_size().x <= 390.0,
		"board fits a 414 px screen with 12 px gutters")
	expect(app.state["board"].size() == 16, "a fresh run is stored")
	expect(not bool(app.state["over"]), "a fresh run is not game over")

	# Swipe classification.
	expect(Main.swipe_direction(Vector2(50, 5)) == "right", "dominant right swipe")
	expect(Main.swipe_direction(Vector2(-40, 0)) == "left", "left swipe at exactly 40 px")
	expect(Main.swipe_direction(Vector2(0, -45)) == "up", "up swipe")
	expect(Main.swipe_direction(Vector2(10, 60)) == "down", "down swipe")
	expect(Main.swipe_direction(Vector2(30, -35)) == "", "short diagonal drag does nothing")

	# A known board: a clip on the far left and one far right on row 3.
	app.load_state(_state({1: _tile(1), 15: _tile(1)}))
	await process_frame
	var before_json: String = JSON.stringify(app.state)
	app._move("left")
	expect(int(app.state["moves"]) == 1, "arrow-style move counts one move")
	expect(app.state["board"][0] != null, "left slide moved the clip to the wall")
	expect(not app.undo_button.disabled, "Undo enables after a move")
	app._undo()
	expect(JSON.stringify(app.state) == before_json, "Undo restores the whole state including PRNG")
	expect(app.undo_button.disabled, "Undo disables when history is empty")

	# Keyboard arrows and WASD.
	app.load_state(_state({1: _tile(1), 15: _tile(1)}))
	app._input(_key(KEY_RIGHT))
	expect(int(app.state["moves"]) == 1 and app.state["board"][3] != null, "right arrow key slides")
	app.load_state(_state({1: _tile(1), 15: _tile(1)}))
	app._input(_key(KEY_D))
	expect(int(app.state["moves"]) == 1 and app.state["board"][3] != null, "D key slides right")

	# Drag gesture on the board frame.
	app.load_state(_state({1: _tile(1), 15: _tile(1)}))
	_drag(app, Vector2(200, 300), Vector2(120, 302))
	expect(int(app.state["moves"]) == 1 and app.state["board"][0] != null, "leftward drag slides left")
	app.load_state(_state({1: _tile(1), 15: _tile(1)}))
	_drag(app, Vector2(200, 300), Vector2(210, 310))
	expect(int(app.state["moves"]) == 0, "a tap-sized drag does nothing")

	# Game over panel.
	var stuck: Dictionary = _state({})
	var full: Array = []
	for i in 16:
		full.append(_tile(1 if ((i / 4) + (i % 4)) % 2 == 0 else 2, 4))
	stuck = {"rng": 9, "pace": "standard", "board": full, "score": 40, "moves": 9, "over": true}
	app.load_state(stuck)
	await process_frame
	expect(app.over_panel.visible, "game over shows the run-over panel")
	expect(app.over_label.text.contains("Score 40"), "run-over panel shows the score")
	app._new_run_now()
	expect(int(app.state["moves"]) == 0 and not app.over_panel.visible, "New run starts a fresh run")

	# Restart confirm path.
	app._move("left")
	app._confirm_restart()
	expect(int(app.state["moves"]) == 0 and app.history.is_empty(), "confirmed Restart clears the run and Undo history")

	# Fresh install starts on the Gentle default.
	expect(app.pace == "gentle" and app.pace_option.selected == 1, "fresh install defaults to Gentle pace")
	# Pace change: asks first, cancel keeps the old pace.
	app._on_pace_selected(0)
	expect(app.pending_pace == "standard" and app.pace == "gentle", "pace waits for confirmation")
	app._cancel_pace()
	expect(app.pace == "gentle" and app.pace_option.selected == 1, "cancelled pace change restores the selector")
	app._on_pace_selected(0)
	app._confirm_pace()
	expect(app.pace == "standard" and str(app.state["pace"]) == "standard", "confirmed pace starts a standard run")
	for c in app.state["board"]:
		if c != null:
			expect(int(c["timer"]) == 4, "standard run opens with 4-move noise")
	app._on_pace_selected(1)
	app._confirm_pace()
	expect(app.pace == "gentle" and str(app.state["pace"]) == "gentle", "confirmed pace starts a gentle run")
	for c in app.state["board"]:
		if c != null:
			expect(int(c["timer"]) == 6, "gentle run opens with 6-move noise")

	# Reduce motion persists.
	app._on_reduce_toggled(true)
	expect(app.board_view.reduced_motion, "reduce motion reaches the board")
	var saved: Dictionary = Progress.load_saved()
	expect(bool(saved["reduced_motion"]) and str(saved["pace"]) == "gentle", "reduce motion and pace persist")

	# Progress survives a relaunch of the scene.
	app._move("left")
	app._move("up")
	var best_now: int = app.best
	var run_json: String = JSON.stringify(app.state)
	app.queue_free()
	await process_frame
	var again: Node = packed.instantiate()
	root.add_child(again)
	await process_frame
	expect(again.pace == "gentle" and again.best == best_now, "relaunch restores pace and best score")
	expect(JSON.stringify(again.state) == run_json, "relaunch restores the run exactly")
	expect(again.reduce_check.button_pressed, "reduce motion switch restores on relaunch")

	# How to play toggles.
	again._toggle_how_to()
	expect(again.how_panel.visible, "How to play opens")
	again._toggle_how_to()
	expect(not again.how_panel.visible, "How to play closes")

	again.queue_free()
	await process_frame
	_cleanup()
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
