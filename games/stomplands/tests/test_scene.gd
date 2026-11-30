extends SceneTree
## Builds the real scene and drives it through its controls. Prints "Scene: N checks, M failures".
const Codes = preload("res://scripts/codes.gd")
const Palette = preload("res://scripts/palette.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Settings = preload("res://scripts/settings.gd")
const SETTINGS_PATH: String = "user://stomplands_settings.json"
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
	push_error("Scene test watchdog: the UI check did not finish")
	quit(1)


func cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func collect(node: Node, out: Array) -> void:
	out.append(node)
	for child in node.get_children():
		collect(child, out)


func one_hut_at(index: int) -> Array:
	var cells: Array = []
	cells.resize(Codes.CELLS)
	cells.fill(Codes.EMPTY)
	cells[index] = Codes.HUT
	return cells


func _run() -> void:
	cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "the main scene loads")
	if packed == null:
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	_check_layout(app)
	_check_palette()
	_check_moves(app)
	await _check_text_size(app)
	_check_panels(app)
	app.queue_free()
	await process_frame
	cleanup()
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_layout(app) -> void:
	expect(app.arrows.size() == 4, "four on-screen arrow buttons")
	for button in app.arrows:
		expect(button.custom_minimum_size.y >= 48.0, "arrow button is at least 48 px tall")
	var nodes: Array = []
	collect(app, nodes)
	var small: int = 0
	for node in nodes:
		if node is Label or node is Button:
			if int(node.get_theme_font_size("font_size")) < 16:
				small += 1
	expect(small == 0, "every label and button uses text of at least 16 px")
	var viewport: Vector2 = app.get_viewport_rect().size
	var needed: Vector2 = app.content.get_combined_minimum_size()
	expect(needed.y <= viewport.y, "the controls fit the portrait height without scrolling (needs %.0f of %.0f)" % [needed.y, viewport.y])
	var font: Font = app.board.get_theme_default_font()
	for glyph in Codes.GLYPHS:
		var text: String = String(glyph)
		if text != "":
			expect(font.has_char(text.unicode_at(0)), "glyph %s exists in the default font" % text)


func _check_palette() -> void:
	var pairs: Array = [
		[Palette.INK, Palette.PAPER], [Palette.PAPER, Palette.BUTTON], [Palette.INK, Palette.BUTTON_ALT],
		[Palette.PAPER, Palette.YOUR_GIANT], [Palette.PAPER, Palette.WILD_GIANT], [Palette.PAPER, Palette.RUBBLE],
		[Palette.INK, Palette.TIER_1], [Palette.INK, Palette.TIER_2], [Palette.INK, Palette.TIER_3],
		[Palette.INK, Palette.TIER_4], [Palette.PAPER, Palette.TIER_5], [Palette.ACCENT_TEXT, Palette.PAPER],
		[Palette.INK, Palette.CELL],
	]
	for pair in pairs:
		var ratio: float = Palette.contrast(pair[0], pair[1])
		expect(ratio >= 4.5, "text contrast is at least 4.5:1 (got %.2f)" % ratio)


func _check_moves(app) -> void:
	app.state = Rules.custom(one_hut_at(0))
	app._refresh()
	var start: Dictionary = app.state.duplicate(true)
	app._move("right")
	expect(int(app.state["moves"]) == 1 and at_index(app.state, 4) == Codes.HUT, "the right arrow slides the Hut to the right edge")
	var key := InputEventKey.new()
	key.keycode = KEY_LEFT
	key.pressed = true
	app._input(key)
	expect(int(app.state["moves"]) == 2 and at_index(app.state, 0) == Codes.HUT, "the left arrow key moves the city")
	app.board.swipe.emit("right")
	expect(int(app.state["moves"]) == 3, "a swipe on the board moves the city")
	app._undo()
	expect(int(app.state["moves"]) == 2 and app.history.size() == 2, "Undo returns to the previous state")
	app._undo()
	app._undo()
	expect(app.state == start and app.history.is_empty(), "unlimited Undo returns to the starting board")
	app._request_restart()
	expect(app.confirm.visible, "Restart asks for confirmation first")
	app._move("right")
	app._restart_now()
	expect(int(app.state["moves"]) == 0 and app.history.is_empty(), "confirmed Restart starts a fresh game")
	app._on_reduce_toggled(true)
	expect(app.reduce_motion and FileAccess.file_exists(SETTINGS_PATH), "Reduce motion is remembered")
	app._on_reduce_toggled(false)


func _check_text_size(app) -> void:
	expect(app.text_scale_option.item_count == 3, "the Text size control offers 100%, 125% and 150%")
	expect(app.text_scale_option.custom_minimum_size.y >= 48.0, "the Text size control is at least 48 px tall")
	var board_before: Dictionary = app.state.duplicate(true)
	app.text_scale_option.item_selected.emit(2)
	await process_frame
	await process_frame
	expect(is_equal_approx(app.text_scale, 1.5), "choosing 150% sets the text scale")
	expect(app.score_label.get_theme_font_size("font_size") == 39, "the score scales with the text size (39 px at 150%)")
	expect(is_equal_approx(float(Settings.load_settings()["text_scale"]), 1.5), "the chosen text size is saved")
	expect(app.state == board_before, "the game state survives a text size change")
	app.qa_set_text_scale(1.25)
	expect(is_equal_approx(app.text_scale, 1.25), "qa_set_text_scale applies 125%")
	expect(is_equal_approx(float(Settings.load_settings()["text_scale"]), 1.5), "qa_set_text_scale does not change the saved choice")
	app.text_scale_option.item_selected.emit(0)
	await process_frame
	await process_frame
	expect(is_equal_approx(app.text_scale, 1.0) and app.score_label.get_theme_font_size("font_size") == 26,
		"back at 100% the score is 26 px")


func at_index(st: Dictionary, index: int) -> int:
	return int((st["cells"] as Array)[index])


func _check_panels(app) -> void:
	app._show_help()
	expect(app.help_panel.visible, "How to play panel opens")
	app._hide_help()
	expect(not app.help_panel.visible, "How to play panel closes")
	var checker: Array = []
	checker.resize(Codes.CELLS)
	for i in range(Codes.CELLS):
		var r: int = i / Codes.SIZE
		var c: int = i % Codes.SIZE
		checker[i] = Codes.HUT if (r + c) % 2 == 0 else Codes.SUBURB
	app.state = Rules.custom(checker)
	app._refresh()
	expect(app.over_panel.visible, "game over panel shows when no move changes the board")
	app._move("left")
	expect(int(app.state["moves"]) == 0, "no input moves the board after game over")
	app._restart_now()
	expect(not app.over_panel.visible and int(app.state["moves"]) == 0, "a new game clears game over")
