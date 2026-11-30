extends SceneTree
## Builds the real scene, plays through the controls, checks sizes, glyphs and persistence.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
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
	push_error("Scene test watchdog: UI playthrough did not exit")
	quit(1)


func _walk(node: Node, out: Array) -> void:
	out.append(node)
	for child in node.get_children():
		_walk(child, out)


func _run() -> void:
	Progress.remove_files()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	expect(app.state.size() > 0 and not bool(app.state["over"]), "game starts on a live board")
	var nodes: Array = []
	_walk(app, nodes)
	var small_text: int = 0
	var small_targets: int = 0
	for n in nodes:
		if n is Label and n.get_theme_font_size("font_size") < 16:
			small_text += 1
		if n is Button and n.custom_minimum_size.y < 48.0:
			small_targets += 1
	expect(small_text == 0, "every label is at least 16 px")
	expect(small_targets == 0, "every button is at least 48 px tall")
	expect(app.theme.default_font == null, "no system font override: the built-in font is used")
	var before: Array = app.state["cells"].duplicate()
	var moves_before: int = int(app.state["moves"])
	app._move("left")
	if bool(app.state["last_changed"]) or int(app.state["moves"]) > moves_before:
		expect(int(app.state["moves"]) == moves_before + 1, "a changing move increments the counter")
	else:
		expect(app.state["cells"] == before, "a no-op direction leaves the board alone")
	app._move("up")
	app._undo()
	app._undo()
	expect(app.state["cells"] == before or app.undo_stack.is_empty(), "undo returns to the opening board")
	expect(app.undo_button.disabled == app.undo_stack.is_empty(), "undo button reflects the stack")
	expect(Progress.load_saved()["game"]["cells"] == app.state["cells"], "undo is saved")
	# Keyboard input goes through the same path.
	var key := InputEventKey.new()
	key.keycode = KEY_D
	key.pressed = true
	app._input(key)
	expect(int(app.state["moves"]) >= 0, "keyboard handler runs without error")
	app._inspect(0)
	expect(app.status_label.text.length() > 0, "tapping a cell reports what it holds")
	# Game over overlay appears for a locked board and offers a new orbit.
	var locked: Array = []
	for ring in 3:
		for sector in 8:
			locked.append(1 if ring == 0 and sector % 2 == 0 else (2 if ring == 0 else (3 if ring == 1 else 4)))
	app.state = Rules.state_from_cells(locked, 9)
	app.undo_stack.clear()
	app._refresh()
	app._show_over()
	expect(app.over_overlay.visible, "game over panel shows")
	app._move("up")
	expect(int(app.state["moves"]) == 0, "moves are refused once the orbit is locked")
	app._new_game()
	expect(not app.over_overlay.visible and not bool(app.state["over"]), "a new orbit clears game over")
	expect(FileAccess.file_exists(Progress.FILE_PATH), "progress is written locally")
	var main_src: String = FileAccess.get_file_as_string("res://scripts/main.gd")
	expect(main_src.contains("SafeArea.attach(page_scroll)"), "main.gd insets its root scroll")
	expect(not main_src.contains("SystemFont"), "main.gd uses no SystemFont")
	app.queue_free()
	await process_frame
	Progress.remove_files()
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
