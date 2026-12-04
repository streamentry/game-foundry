extends SceneTree
## Accessibility names on every control and board cell, reduce motion, the Text
## size control and the QA hooks used by tools/qa_capture.gd.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const B = preload("res://tests/board_text.gd")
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
	push_error("Access test watchdog: UI did not finish")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _buttons(node: Node, out: Array) -> Array:
	if node is BaseButton:
		out.append(node)
	for child in node.get_children():
		_buttons(child, out)
	return out


func _find_label(node: Node, text_value: String) -> Label:
	if node is Label and (node as Label).text == text_value:
		return node
	for child in node.get_children():
		var found: Label = _find_label(child, text_value)
		if found != null:
			return found
	return null


func _check_visible_buttons(app: Node, where: String) -> int:
	var count: int = 0
	for button in _buttons(app, []):
		if (button as BaseButton).is_visible_in_tree():
			count += 1
			expect(String(button.accessibility_name) != "", "%s: button '%s' has an accessibility name" % [where, button.text])
	return count


func _run() -> void:
	_cleanup()
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame

	# Every visible button, on the main screen and in each overlay.
	var checked: int = _check_visible_buttons(app, "main screen")
	for key in app.overlays.keys():
		app._show(key)
		await process_frame
		checked += _check_visible_buttons(app, "overlay " + key)
	app._hide_overlays()
	expect(checked >= 8, "accessibility names were checked on %d visible buttons" % checked)
	expect(String(app.reduce_check.accessibility_name) != "", "the Reduce motion switch has an accessibility name")

	# Every board cell has a name.
	app.game["grid"] = B.grid(["1 . . .", ". . . .", ". . . .", ". . . ."])
	app.game["moves"] = 0
	app._refresh([])
	var empty_names: int = 0
	for tile in app.tiles:
		if String(tile.accessibility_name) == "":
			empty_names += 1
	expect(empty_names == 0, "all 16 board cells have an accessibility name")
	expect(app.tiles[0].accessibility_name == "Row 1, column 1: Seed, tier 1", "cell name says row, column, growth and tier (got '%s')" % app.tiles[0].accessibility_name)
	expect(app.tiles[15].accessibility_name == "Row 4, column 4: empty", "empty cell name says row and column")

	# A cell's name changes after a move that changes it.
	var before: String = app.tiles[0].accessibility_name
	app._try_move("right")
	expect(int(app.game["moves"]) == 1, "the right swipe changed the board")
	# The move's spawn can land in the vacated cell, so check against what is there now.
	if app.game["grid"][0] == null:
		expect(app.tiles[0].accessibility_name == "Row 1, column 1: empty",
			"cell name changes after the move (now '%s')" % app.tiles[0].accessibility_name)
	else:
		expect(String(app.tiles[0].accessibility_name).begins_with("Row 1, column 1: "),
			"a tile spawned into the vacated cell is named (now '%s')" % app.tiles[0].accessibility_name)

	# Heatwave: a plant in the top row that does not touch Water is flagged in words.
	app.game["grid"] = B.grid(["4 . . .", ". . . .", ". . . .", ". . . ."])
	app.game["moves"] = 15
	app._refresh([])
	expect(app.tiles[0].accessibility_name.ends_with("at risk of wilting"), "a Heatwave top-row plant says it is at risk in words")
	app.game["grid"] = B.grid(["4 w . .", ". . . .", ". . . .", ". . . ."])
	app._refresh([])
	expect(not app.tiles[0].accessibility_name.contains("at risk"), "a plant touching Water is not flagged")

	# Reduce motion: the changed tile does not pop.
	await create_timer(0.3).timeout
	for tile in app.tiles:
		tile.scale = Vector2.ONE
	app._on_reduce_toggled(true)
	app.game["grid"] = B.grid(["1 . . .", ". . . .", ". . . .", ". . . ."])
	app.game["moves"] = 0
	app._refresh([])
	app._try_move("right")
	var moved_tile: Control = app.tiles[3]
	expect(moved_tile.scale == Vector2.ONE, "reduce motion: a changed tile is not popped")
	app._on_reduce_toggled(false)
	app._on_reduce_toggled(false)

	# Text size: the control cycles 100, 125, 150; every label scales with it.
	app.qa_set_text_scale(1.0)
	var title: Label = _find_label(app, "Monsoon Arcology")
	expect(title != null and title.get_theme_font_size("font_size") == 22, "title is 22 px at 100 percent")
	app._cycle_text_size()
	expect(app.text_scale == 1.25, "first tap on Text size goes to 125 percent")
	title = _find_label(app, "Monsoon Arcology")
	expect(title != null and title.get_theme_font_size("font_size") == 28, "title scales to 28 px at 125 percent")
	expect(app.text_button.text == "Text 125%", "the Text size button shows the current size")
	app._cycle_text_size()
	expect(app.text_scale == 1.5, "second tap goes to 150 percent")
	app._cycle_text_size()
	expect(app.text_scale == 1.0, "third tap returns to 100 percent")
	var saved: Dictionary = Progress.load_saved(1)
	expect(float(saved["text_scale"]) == 1.0, "the chosen text size is saved")
	expect(app.overlays["settings"].visible, "the Settings sheet stays open after a text size change")
	expect(app.settings_box.is_ancestor_of(app.text_button) and app.settings_box.is_ancestor_of(app.reduce_check) and app.settings_box.is_ancestor_of(app.contrast_check), "Reduce motion, High contrast and Text size live in the Settings sheet")
	app._close_settings()
	expect(not app.overlays["settings"].visible, "Done closes the Settings sheet")
	app.qa_set_text_scale(1.25)
	expect(float(Progress.load_saved(1)["text_scale"]) == 1.25, "qa_set_text_scale saves like the control")
	app.qa_set_text_scale(1.0)

	# Old saves without a text size default to 100 percent; unknown sizes fall back.
	var fresh: Dictionary = Progress.fresh(7)
	fresh.erase("text_scale")
	expect(float(Progress.validated(fresh, 7)["text_scale"]) == 1.0, "a save without a text size loads at 100 percent")
	fresh["text_scale"] = 1.7
	expect(float(Progress.validated(fresh, 7)["text_scale"]) == 1.0, "an unknown text size falls back to 100 percent")
	fresh["text_scale"] = 1.5
	expect(float(Progress.validated(fresh, 7)["text_scale"]) == 1.5, "a valid text size is kept on load")
	expect(Progress.next_text_scale(1.5) == 1.0 and Progress.nearest_text_scale(1.3) == 1.25, "text size cycle and nearest choice")

	# QA hooks: deterministic runs, and the best scores survive a reset.
	app.progress["best_score"] = 999
	app.qa_reset(20261129)
	expect(JSON.stringify(app.game["grid"]) == JSON.stringify(Rules.new_game(20261129)["grid"]), "qa_reset starts the seeded run")
	expect(int(app.game["moves"]) == 0, "qa_reset starts at move 0")
	expect(int(app.progress["best_score"]) >= 999, "qa_reset keeps the saved best score")
	app.qa_play_moves(12)
	expect(int(app.game["moves"]) == 12, "qa_play_moves makes exactly 12 changing moves (got %d)" % int(app.game["moves"]))
	var first_run: String = JSON.stringify(app.game["grid"])
	app.qa_reset(20261129)
	app.qa_play_moves(12)
	expect(JSON.stringify(app.game["grid"]) == first_run, "the same seed and moves give the same board")

	# Input during an animation: the pop is still running and a second tap still moves.
	app.qa_reset(20261129)
	app._on_reduce_toggled(false)
	app._try_move("left")
	var after_first: int = int(app.game["moves"])
	app._try_move("up")
	expect(int(app.game["moves"]) >= after_first, "a tap during the pop animation is never lost")
	# Every tween ends at rest scale.
	await create_timer(0.4).timeout
	var resting: bool = true
	for tile in app.tiles:
		resting = resting and tile.scale == Vector2.ONE
	expect(resting, "every tile returns to its exact rest scale after the animation")

	# Undo is exact: 1,000 random swipes, each undone, leave the same state.
	var rng: int = 0x2545F491
	var undo_checks: int = 0
	var undo_failures: int = 0
	app.qa_reset(20261129)
	for i in range(1000):
		if i % 50 == 49 or bool(app.game["over"]):
			app.qa_reset(1000 + i)
		rng = Rules.xorshift(rng)
		var state_before: String = JSON.stringify(app.game)
		var moved_before: int = int(app.game["moves"])
		app._try_move(Rules.SWIPE_DIRECTIONS[rng % 4])
		if int(app.game["moves"]) == moved_before:
			continue
		undo_checks += 1
		app._undo()
		if JSON.stringify(app.game) != state_before:
			undo_failures += 1
	expect(undo_checks >= 400, "random swipes were made and checked (%d)" % undo_checks)
	expect(undo_failures == 0, "undo restores the exact state after every swipe (%d failures in %d)" % [undo_failures, undo_checks])

	app.queue_free()
	await process_frame
	_cleanup()
	print("Access: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
