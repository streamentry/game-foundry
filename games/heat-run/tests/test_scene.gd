extends SceneTree
## Heat Run scene: the screen builds, and moves through the real input paths
## (keyboard, on-screen arrows, pointer swipe, Undo) change the board and save.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func key_event(code: int) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func press_event(at: Vector2, pressed: bool) -> InputEventMouseButton:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = at
	return ev


func _initialize() -> void:
	Progress.delete_saved()
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		finish()
		return
	var app: Control = packed.instantiate()
	root.add_child(app)
	await process_frame
	var board: BoardView = app.board
	expect(board.tile_count() == 16, "board shows sixteen tiles")
	expect(int(app.game["moves"]) == 0, "a fresh screen starts a new run")
	expect(app.pad.size() == 4, "four on-screen arrow buttons exist")
	expect(BoardView.direction_for(Vector2(50, 10)) == "right", "dominant horizontal swipe right")
	expect(BoardView.direction_for(Vector2(-10, -60)) == "up", "dominant vertical swipe up")
	expect(BoardView.direction_for(Vector2(30, 20)) == "", "short drag is not a swipe")

	app.game = _seeded_board(app.game)
	var start_cells: Array = app.game["cells"].duplicate()
	var dir: String = _changing_direction(app.game)
	expect(dir != "", "test board has a changing direction")

	app._input(key_event(_key_for(dir)))
	expect(int(app.game["moves"]) == 1, "keyboard arrow moves the board")
	expect(not Rules.same(app.game["cells"], start_cells), "board cells changed after a key press")
	expect(FileAccess.file_exists(Progress.FILE_PATH), "successful move saves locally")

	app.undo_button.emit_signal("pressed")
	expect(int(app.game["moves"]) == 0 and Rules.same(app.game["cells"], start_cells), "Undo button restores the board")

	var button_dir: String = _changing_direction(app.game)
	app.pad[button_dir].emit_signal("pressed")
	expect(int(app.game["moves"]) == 1, "on-screen arrow moves the board")
	app.undo_button.emit_signal("pressed")

	app.game = _seeded_board(app.game)
	var swipe_dir: String = _changing_direction(app.game)
	var from: Vector2 = Vector2(200, 200)
	var to: Vector2 = from + _vector_for(swipe_dir) * 80.0
	board._gui_input(press_event(from, true))
	board._gui_input(press_event(to, false))
	expect(int(app.game["moves"]) == 1, "pointer swipe on the board moves it")

	var before_noop: Dictionary = app.game.duplicate(true)
	app.apply_direction("nowhere")
	expect(Rules.same(before_noop, app.game), "invalid direction leaves the run alone")

	app.how_root.visible = true
	app._input(key_event(KEY_LEFT))
	expect(int(app.game["moves"]) == 1, "keys are ignored while the help panel is open")
	app.how_root.visible = false

	var saved: Dictionary = Progress.load_saved(1)
	expect(Rules.same(saved["game"], app.game), "the screen's run is what was saved")
	app.queue_free()
	await process_frame
	Progress.delete_saved()
	finish()


## A board with a few known tiles so a swipe is certain to change something.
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


func _changing_direction(state: Dictionary) -> String:
	for dir in ["left", "up", "right", "down"]:
		if bool(Rules.slide_board(state["cells"], dir)["changed"]):
			return dir
	return ""


func _key_for(dir: String) -> int:
	match dir:
		"up":
			return KEY_UP
		"down":
			return KEY_DOWN
		"left":
			return KEY_LEFT
	return KEY_RIGHT


func _vector_for(dir: String) -> Vector2:
	match dir:
		"up":
			return Vector2(0, -1)
		"down":
			return Vector2(0, 1)
		"left":
			return Vector2(-1, 0)
	return Vector2(1, 0)


func finish() -> void:
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
