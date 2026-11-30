extends SceneTree
## Scene checks: the main scene builds, moves through the real controls change
## the board, undo and restart work, the poster appears at game over, the text
## size control scales the UI and reduce motion stops the flash.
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
	expect(app.name_rows.size() == Rules.CELLS and app.mark_rows.size() == Rules.CELLS, "every cell has name and mark lines")
	expect(_labels_at_least(app, 16), "all text is at least 16 px at 100%")
	expect(app.pad_buttons.size() == 4, "four arrow buttons")
	for direction in app.pad_buttons.keys():
		var pad: Button = app.pad_buttons[direction]
		expect(pad.custom_minimum_size.x >= 48 and pad.custom_minimum_size.y >= 48, "arrow %s is at least 48 px" % direction)
	expect(app.scale_buttons.size() == 3, "text size offers 100, 125 and 150 percent")
	for choice in app.scale_buttons.keys():
		var option: Button = app.scale_buttons[choice]
		expect(option.custom_minimum_size.y >= 48, "text size button %s is at least 48 px tall" % str(choice))
	expect(app.undo_button.disabled, "undo is disabled before any move")
	expect(not app.poster_panel.visible, "poster hidden during play")
	expect(not app.howto_panel.visible, "how-to panel starts closed")
	expect(app.howto_panel.find_children("*", "Label", true, false).size() >= 12 * 2, "recipe book lists every recipe")
	expect(app.tray.get_global_rect().size.x > 300.0, "board tray is wide enough to swipe on")

	var before: Array = app.game["board"].duplicate()
	var direction: String = _legal_direction(app.game)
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

	var centre: Vector2 = app.tray.size * 0.5
	_swipe_mouse(app, centre, Vector2(20, 2))
	expect(int(app.game["moves"]) == 0, "a 20 px drag is not a swipe")
	_swipe_mouse(app, centre, Vector2(60, 4))
	expect(int(app.game["moves"]) == 1 or app.status_label.text.contains("Nothing moves"), "a 60 px horizontal drag swipes")
	app.undo_button.pressed.emit()

	expect(app.hint_button.custom_minimum_size.y >= 48, "the next cut hint button is at least 48 px tall")
	var before_hint: Dictionary = app.game.duplicate(true)
	app.status_label.text = ""
	app.hint_button.pressed.emit()
	expect(app.game == before_hint, "the next cut hint changes nothing in the game state")
	expect(app.status_label.text != "", "the next cut hint sets a status line")

	app.dialog.confirmed.emit()
	expect(int(app.game["moves"]) == 0 and not bool(app.game["over"]), "restart confirm starts a new film")

	app.game = _stuck_state()
	app._refresh()
	expect(app.poster_panel.visible, "poster panel appears at game over")
	expect(app.poster_title.text != "", "poster has a title")
	expect(app.poster_stars.text.contains("/5 stars"), "poster shows the star text")
	expect(app.star_row.stars == int(Poster.make(app.game)["stars"]), "drawn stars match the rating")
	app._on_share()
	expect(app.copied_label.text == "Copied", "share confirms with Copied")
	expect(Poster.share_text(Poster.make(app.game)).contains(app.poster_title.text), "share text carries the poster title")
	expect(not app._on_direction("left") and app.status_label.text.contains("wrapped"), "a wrapped film refuses further moves")
	app.game = Rules.new_game(31337)
	app._refresh()

	_check_text_size(app)
	await _check_reduce_motion(app)
	await _check_pop_scale(app)

	app._on_toggle_howto()
	expect(app.howto_panel.visible, "how-to toggles open")
	app.queue_free()
	await process_frame
	_cleanup()
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_text_size(app) -> void:
	var score_px: int = app.score_label.get_theme_font_size("font_size")
	expect(score_px == 18, "stats are 18 px at 100%%, got %d" % score_px)
	app.qa_set_text_scale(1.5)
	expect(app.score_label.get_theme_font_size("font_size") == 27, "150% scales stats to 27 px")
	expect(app.status_label.get_theme_font_size("font_size") == 24, "150% scales body text to 24 px")
	expect(app.scale_buttons[1.5].button_pressed and not app.scale_buttons[1.0].button_pressed, "the 150% option shows as selected")
	expect(Progress.load_saved(0)["text_scale"] == 1.5, "text size is saved on this device")
	app.qa_set_text_scale(1.25)
	expect(app.score_label.get_theme_font_size("font_size") == 23, "125% scales stats to 23 px (18 x 1.25 rounded)")
	app.qa_set_text_scale(1.0)
	expect(app.score_label.get_theme_font_size("font_size") == 18, "100% restores 18 px")
	app.qa_set_text_scale(1.0)


func _check_reduce_motion(app) -> void:
	# Let the fades from the earlier swipes finish before reading cell opacity.
	await create_timer(0.5).timeout
	app.reduce_motion_toggle.button_pressed = true
	expect(bool(app.data["reduce_motion"]) and app.reduce_motion_toggle.text == "Reduce motion: on", "the reduce motion button saves and states on")
	app.reduce_motion_toggle.button_pressed = false
	expect(not bool(app.data["reduce_motion"]) and app.reduce_motion_toggle.text == "Reduce motion: off", "the reduce motion button saves and states off")
	var step: String = _legal_direction(app.game)
	app.data["reduce_motion"] = true
	app._on_direction(step)
	var still: bool = true
	for panel in app.cell_panels:
		still = still and (panel as Control).modulate == Color.WHITE
	expect(still, "reduce motion leaves every cell at full opacity")
	app.undo_button.pressed.emit()
	app.data["reduce_motion"] = false
	app._on_direction(step)
	var flashed: bool = false
	for panel in app.cell_panels:
		flashed = flashed or (panel as Control).modulate.a < 1.0
	expect(flashed, "without reduce motion a changed cell fades in")
	await create_timer(0.5).timeout
	var rested: bool = true
	for panel in app.cell_panels:
		rested = rested and (panel as Control).modulate == Color.WHITE
	expect(rested, "every fade ends at exactly full white")
	app.undo_button.pressed.emit()


## A board with the given ids in row 0 (cells 0 to 3), the rest empty.
func row0(a: String, b: String, c: String = "", d: String = "") -> Array:
	var board: Array = []
	for i in range(Rules.CELLS):
		board.append("")
	board[0] = a
	board[1] = b
	board[2] = c
	board[3] = d
	return board


## Puts a hand-built board in the game, with no history and not over.
func _set_board(app, board: Array) -> void:
	app.game = Rules.new_game(31337)
	app.game["board"] = board
	app.game["over"] = false
	app.game["history"] = []
	app._refresh()


## Cut pops: a made cell pops and settles at exactly one and white; reduce motion
## keeps scale at one at once. A Tier 4 made tile adds the big-moment sentence.
func _check_pop_scale(app) -> void:
	await create_timer(0.5).timeout
	app.data["reduce_motion"] = false
	# Setup + Payoff make Plot Twist (cell 0); Mind-Bender + Heartbreaker make Cult Classic (cell 1).
	_set_board(app, row0("setup", "payoff", "mind_bender", "heartbreaker"))
	app._on_direction("left")
	expect(app.pop_tweens.has(0) and app.pop_tweens.has(1), "a made cell starts a pop")
	expect(app.status_label.text.ends_with("A Tier 4 scene: Cult Classic."), "a Tier 4 cut names the scene in the status line, got: " + app.status_label.text)
	await create_timer(0.5).timeout
	var settled: bool = true
	for panel in app.cell_panels:
		settled = settled and (panel as Control).scale == Vector2.ONE and (panel as Control).modulate == Color.WHITE
	expect(settled, "every cell ends at scale one and full white after the pops")

	_set_board(app, row0("setup", "payoff"))
	app._on_direction("left")
	expect(not app.status_label.text.contains("A Tier"), "a Tier 2 cut adds no big-moment sentence")
	await create_timer(0.5).timeout

	app.data["reduce_motion"] = true
	_set_board(app, row0("setup", "payoff"))
	app._on_direction("left")
	var still: bool = true
	for panel in app.cell_panels:
		still = still and (panel as Control).scale == Vector2.ONE
	expect(still, "reduce motion keeps every cell at scale one right after a swipe")
	expect(app.pop_tweens.is_empty(), "reduce motion starts no pop")
	app.data["reduce_motion"] = false


func _legal_direction(state: Dictionary) -> String:
	for candidate in Rules.DIRECTIONS:
		if bool(Rules.apply_move(state, str(candidate))["changed"]):
			return str(candidate)
	return ""


## Mouse press at `from` and release at `from + delta`, in board-local pixels,
## delivered to the board handler the tray calls for each GUI event.
func _swipe_mouse(app, from: Vector2, delta: Vector2) -> void:
	app._on_board_input(_mouse(true, from))
	app._on_board_input(_mouse(false, from + delta))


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
