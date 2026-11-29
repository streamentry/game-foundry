extends SceneTree
## Scene checks: the main scene builds, moves through the real controls change
## the board, undo and restart work, and the poster appears at game over.
const Rules = preload("res://scripts/rules.gd")
const Poster = preload("res://scripts/poster.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(30.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Scene test watchdog: the UI check did not finish")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _labels_at_least(node: Node, px: int) -> bool:
	for child in node.get_children():
		if child is Label and child.get_theme_font_size("font_size") < px:
			return false
		if not _labels_at_least(child, px):
			return false
	return true


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	expect(app.cell_panels.size() == Rules.CELLS, "sixteen board cells are built")
	expect(app.name_labels.size() == Rules.CELLS, "every cell has a name label")
	expect(_labels_at_least(app, 16), "all text is at least 16 px")
	expect(app.pad_buttons.size() == 4, "four arrow buttons")
	for direction in app.pad_buttons.keys():
		var pad: Button = app.pad_buttons[direction]
		expect(pad.custom_minimum_size.x >= 48 and pad.custom_minimum_size.y >= 48, "arrow %s is at least 48 px" % direction)
	expect(app.undo_button.disabled, "undo is disabled before any move")
	expect(not app.poster_panel.visible, "poster hidden during play")
	expect(not app.howto_panel.visible, "how-to panel starts closed")
	expect(app.howto_panel.find_children("*", "Label", true, false).size() >= 12 * 2, "recipe book lists every recipe")
	var font: Font = ThemeDB.fallback_font
	for glyph in app.GLYPHS.slice(1) + [app.MONTAGE_GLYPH]:
		expect(font.has_char(str(glyph).unicode_at(0)), "default font has tile glyph %s" % glyph)

	var before: Array = app.game["board"].duplicate()
	var direction: String = ""
	for candidate in Rules.DIRECTIONS:
		if bool(Rules.apply_move(app.game, str(candidate))["changed"]):
			direction = str(candidate)
			break
	expect(direction != "", "the opening board has a legal move")
	app.pad_buttons[direction].pressed.emit()
	expect(int(app.game["moves"]) == 1, "an arrow button press makes a move")
	expect(app.game["board"] != before, "the board changes after an arrow press")
	expect(not app.undo_button.disabled, "undo enables after a move")
	app.undo_button.pressed.emit()
	expect(app.game["board"] == before and int(app.game["moves"]) == 0, "undo restores the board")

	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_DOWN
	app._unhandled_input(key)
	expect(int(app.game["moves"]) == 1 or app.status_label.text.contains("Nothing moves"), "keyboard arrows are routed")
	app.undo_button.pressed.emit()

	app._on_board_input(_mouse(true, Vector2(200, 300)))
	app._on_board_input(_mouse(false, Vector2(220, 302)))
	expect(int(app.game["moves"]) == 0, "a 20 px drag is not a swipe")
	app._on_board_input(_mouse(true, Vector2(200, 300)))
	app._on_board_input(_mouse(false, Vector2(200 + 60, 304)))
	expect(int(app.game["moves"]) == 1 or app.status_label.text.contains("Nothing moves"), "a 60 px horizontal drag swipes")
	app.undo_button.pressed.emit()

	app.dialog.confirmed.emit()
	expect(int(app.game["moves"]) == 0 and not bool(app.game["over"]), "restart confirm starts a new film")

	app.game = _stuck_state()
	app._refresh()
	expect(app.poster_panel.visible, "poster panel appears at game over")
	expect(app.poster_title.text != "", "poster has a title")
	expect(app.poster_stars.text.contains("/5)"), "poster shows the star text")
	app._on_share()
	expect(app.copied_label.text == "Copied", "share confirms with Copied")
	expect(Poster.share_text(Poster.make(app.game)).contains(app.poster_title.text), "share text carries the poster title")
	app._on_direction("left")
	expect(app.status_label.text.contains("wrapped"), "a wrapped film refuses further moves")

	app._on_toggle_howto()
	expect(app.howto_panel.visible, "how-to toggles open")
	app.queue_free()
	await process_frame
	_cleanup()
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _mouse(pressed: bool, at: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	return event


## A full board with no legal move (no recipe pairs, no empty cells).
func _stuck_state() -> Dictionary:
	var cycle: Array = ["setup", "hero", "chase", "romance"]
	var board: Array = []
	for r in range(Rules.SIZE):
		for c in range(Rules.SIZE):
			board.append(cycle[(c + r) % 4])
	return {"board": board, "score": 120, "moves": 9, "rng": 555, "over": true,
		"history": [], "changed": false}
