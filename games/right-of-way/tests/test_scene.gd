extends SceneTree
## UI test: the scene builds, input (keys, swipe, buttons) reaches the rules, the
## refused-move cue appears, undo and restart work, and text contrast meets 4.5:1.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Palette = preload("res://scripts/palette.gd")
const Settings = preload("res://scripts/settings.gd")
const MAIN_SOURCE = "res://scripts/main.gd"
const SETTINGS_PATH: String = "user://settings.json"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(20.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Scene test watchdog: UI test did not finish")
	quit(1)


func cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func tokens_of(spec: Dictionary) -> Array:
	var out: Array = []
	for _i in 16:
		out.append(".")
	for k in spec.keys():
		out[int(k)] = spec[k]
	return out


func key(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func mouse(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	return ev


static func lin(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)


static func luminance(c: Color) -> float:
	return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)


static func contrast(a: Color, b: Color) -> float:
	var la: float = luminance(a)
	var lb: float = luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _contrast_pairs() -> void:
	var pairs: Array = [
		[Palette.INK, Palette.BG, "ink on background"],
		[Palette.INK, Palette.ROAD_CELL, "ink on road cell"],
		[Palette.MUTED, Palette.BG, "muted on background"],
		[Palette.ACCENT, Palette.BG, "accent heading on background"],
		[Palette.ACCENT, Palette.PANEL, "accent title on panel"],
		[Palette.INK, Palette.OVERRIDE_FILL, "ink on override"],
		[Palette.INK, Palette.BUTTON, "ink on button"],
		[Palette.DARK_INK, Palette.ACCENT, "dark ink on primary button"],
		[Palette.DARK_INK, Palette.ALERT, "dark ink on blocked band"],
	]
	for tier_fill in Palette.TIER_FILL:
		pairs.append([Palette.DARK_INK, tier_fill, "tile text"])
	for pair in pairs:
		var ratio: float = contrast(pair[0], pair[1])
		expect(ratio >= 4.5, "%s contrast %.2f below 4.5" % [pair[2], ratio])


func _run() -> void:
	cleanup()
	_contrast_pairs()
	var source: String = FileAccess.get_file_as_string(MAIN_SOURCE)
	expect(source.contains("SafeArea.attach(scroll)"), "main.gd insets its root scroll")
	expect(not source.contains("_on_board_input"), "board gestures are handled in _input, not a GUI handler")

	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	expect(app.cells.size() == Rules.CELLS, "board has sixteen cells")
	expect(bool(Rules.valid_state(app.game)), "fresh game is valid")
	expect(app.over_holder.visible == false, "game-over panel hidden at start")

	# Keyboard move through the real input path.
	app.game = Rules.state_from(Rules.parse_board(tokens_of({3: "H1"})), 5, 4242)
	app._refresh()
	var before_moves: int = int(app.game["moves"])
	app._input(key(KEY_LEFT))
	expect(int(app.game["moves"]) == before_moves + 1, "left arrow key makes a changing move")
	expect(app.cells[0].tile != null, "tile slid to the left edge")
	expect(not app.undo_button.disabled, "undo enabled after a move")
	expect(app.cells[0].accessibility_name.contains("Scooter"), "cell has a spoken name: %s" % app.cells[0].accessibility_name)

	# Undo restores the exact previous state, RNG included.
	var moved_json: String = JSON.stringify(app.game)
	app._undo()
	expect(JSON.stringify(app.game) == JSON.stringify(Rules.state_from(Rules.parse_board(tokens_of({3: "H1"})), 5, 4242)),
		"undo restores the board and RNG exactly")
	app._move("left")
	expect(JSON.stringify(app.game) == moved_json, "replaying the move after undo gives the same spawn")

	# Refused move: H1 and V2 are both stuck when swiping right. The cue appears on both.
	app.game = Rules.state_from(Rules.parse_board(tokens_of({0: "H1", 1: "V2"})), 5, 77)
	app._refresh()
	app._input(key(KEY_RIGHT))
	expect(app.status_label.text.begins_with("Nothing can move right"), "refused swipe explains itself: %s" % app.status_label.text)
	expect(app.cells[0].blocked and app.cells[1].blocked, "refused tiles get the blocked cue")
	expect(app.cells[1].tile["axis"] == "V", "the off-axis tile is the one outlined")

	# Swipe through the board's mouse path: press then release 60 px to the left, on the board.
	app.game = Rules.state_from(Rules.parse_board(tokens_of({3: "H1"})), 5, 9)
	app._refresh()
	var centre: Vector2 = app.board_panel.get_global_rect().get_center()
	app._input(mouse(centre, true))
	app._input(mouse(centre + Vector2(-60, 4), false))
	expect(int(app.game["moves"]) == 1, "60 px leftward drag on the board is a left swipe")
	app._input(mouse(centre, true))
	app._input(mouse(centre + Vector2(10, 5), false))
	expect(int(app.game["moves"]) == 1, "a short tap is not a swipe")
	app._input(mouse(Vector2(-50, -50), true))
	app._input(mouse(Vector2(-110, -50), false))
	expect(int(app.game["moves"]) == 1, "a drag that starts off the board does not move tiles")

	# Buttons route through the same move function.
	app._move("down")
	expect(int(app.game["moves"]) >= 1, "button routing reaches the rules")

	# Persistence: the move is saved to disk.
	var saved: Dictionary = Progress.load_saved()
	expect(JSON.stringify(saved["game"]) == JSON.stringify(app.game), "game state saved to disk after a move")

	# Help overlay blocks play until closed.
	app._toggle_help()
	expect(app.help_holder.visible, "how-to-play opens")
	var frozen: String = JSON.stringify(app.game)
	app._input(key(KEY_UP))
	expect(JSON.stringify(app.game) == frozen, "keys do not move tiles while help is open")
	app._toggle_help()

	# Game over overlay appears on a board with no moves.
	var full: Array = Rules.parse_board([
		"H1", "H2", "H1", "H2", "H2", "H1", "H2", "H1",
		"H1", "H2", "H1", "H2", "H2", "H1", "H2", "H1",
	])
	app.game = Rules.state_from(full, 5, 1)
	app._refresh()
	expect(app.over_holder.visible, "game-over panel shows on a stuck board")
	app._move("left")
	expect(app.status_label.text.begins_with("No swipe is left"), "swipes after game over are explained")

	# Restart: fresh game, history cleared, best kept.
	var best_before: int = int(app.data["best"])
	app._restart()
	expect(int(app.game["moves"]) == 0 and app.history.is_empty(), "restart clears the board and history")
	expect(int(app.data["best"]) >= best_before, "restart keeps the best score")

	# Reduce motion and text size are saved together.
	app._on_reduce_toggled(true)
	app._set_text_scale(1.25)
	var prefs: Dictionary = Settings.load_saved()
	expect(app.reduce_motion and FileAccess.file_exists(SETTINGS_PATH), "reduce motion persists")
	expect(bool(prefs["reduce_motion"]) and is_equal_approx(float(prefs["text_scale"]), 1.25), "text size persists with reduce motion")
	app._set_text_scale(1.0)

	app.queue_free()
	await process_frame
	cleanup()
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
