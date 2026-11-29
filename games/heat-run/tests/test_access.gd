extends SceneTree
## Accessibility and motion: every button and board cell has a screen-reader
## name that follows the board; reduce motion stops the tile pop; every tween
## ends at rest; back-to-back moves are never lost; no text is under 16 px at
## either text size; the How to play card explains the rule.
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	Progress.delete_saved()
	call_deferred("_run")


func _run() -> void:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await _names_and_cells(app)
	await _reduce_motion(app)
	await _motion_rest(app)
	await _back_to_back(app)
	await _text_sizes(app)
	_how_to_play(app)
	app.queue_free()
	await process_frame
	Progress.delete_saved()
	finish()


func _names_and_cells(app: Control) -> void:
	var unnamed: Array = []
	_collect_buttons(app, unnamed)
	expect(unnamed.is_empty(), "every button has an accessibility name (unnamed: %s)" % str(unnamed))
	var board: BoardView = app.board
	expect(board.tile_count() == 16, "board has sixteen cells")
	for i in range(16):
		var cell: Control = board.get_child(0).get_child(i)
		expect(cell.accessibility_name != "", "cell %d has a name" % (i + 1))
	app.game = _seeded_board(app.game)
	app._refresh(false)
	var cell_one: Control = board.get_child(0).get_child(0)
	expect(cell_one.accessibility_name == "Row 1, column 1: empty", "an empty cell says so, got \"%s\"" % cell_one.accessibility_name)
	var cell_two: Control = board.get_child(0).get_child(1)
	expect(cell_two.accessibility_name == "Row 1, column 2: Petty Theft, tier 1", "a tier cell names its row, column and tier, got \"%s\"" % cell_two.accessibility_name)
	var before: Array = []
	for i in range(16):
		before.append((board.get_child(0).get_child(i) as Control).accessibility_name)
	var dir: String = app._changing_direction()
	app.apply_direction(dir)
	var changed: int = 0
	for i in range(16):
		if (board.get_child(0).get_child(i) as Control).accessibility_name != before[i]:
			changed += 1
	expect(changed > 0, "a cell's name changes after a move that changes it (%d changed)" % changed)
	var special_cell: String = ""
	app.game["cells"][5] = Catalog.PATROL
	app._refresh(false)
	special_cell = (board.get_child(0).get_child(5) as Control).accessibility_name
	expect(special_cell.contains("Patrol car"), "a Patrol cell says what it does, got \"%s\"" % special_cell)
	app.game = _seeded_board(app.game)
	app._refresh(false)


func _reduce_motion(app: Control) -> void:
	await self.create_timer(0.4).timeout
	app._toggle_motion(true)
	app.game = _seeded_board(app.game)
	app._refresh(false)
	var dir: String = app._changing_direction()
	app.apply_direction(dir)
	var pops: int = 0
	for tile in app.board.get_child(0).get_children():
		if (tile as Control).scale != Vector2.ONE:
			pops += 1
	expect(pops == 0, "reduce motion: no tile pops (%d)" % pops)
	app._toggle_motion(false)
	app.game = _seeded_board(app.game)
	app._refresh(false)
	app.apply_direction(app._changing_direction())
	pops = 0
	for tile in app.board.get_child(0).get_children():
		if (tile as Control).scale != Vector2.ONE:
			pops += 1
	expect(pops > 0, "motion on: a changed tile starts a pop (%d)" % pops)
	await create_timer(0.4).timeout
	expect(_all_at_rest(app), "motion on: every tile ends at its exact rest scale")


func _motion_rest(app: Control) -> void:
	app.game = _seeded_board(app.game)
	app._refresh(true)
	for i in range(3):
		app.apply_direction(app._changing_direction())
		await process_frame
	await create_timer(0.4).timeout
	expect(_all_at_rest(app), "after repeated moves every tween is back at rest")
	app.board.nudge()
	await create_timer(0.3).timeout
	expect(app.board.modulate == Color.WHITE, "the no-op tint returns to exactly white")


func _back_to_back(app: Control) -> void:
	app.game = _seeded_board(app.game)
	app._refresh(false)
	var before: int = int(app.game["moves"])
	var first: String = app._changing_direction()
	app.apply_direction(first)
	var second: String = app._changing_direction()
	app.apply_direction(second)
	expect(int(app.game["moves"]) == before + 2, "two moves in the same frame are both applied (%d)" % (int(app.game["moves"]) - before))
	await process_frame


func _text_sizes(app: Control) -> void:
	for scale in Catalog.TEXT_SCALES:
		app.set_text_scale(float(scale))
		await process_frame
		var small: Array = []
		_collect_small_text(app, small)
		expect(small.is_empty(), "no text under 16 px at %d%% (%s)" % [roundi(float(scale) * 100.0), str(small)])
	var saved: Dictionary = Progress.load_saved(1)
	expect(absf(float(saved["text_scale"]) - 1.5) < 0.001, "the text size is saved with the settings")
	app.set_text_scale(1.0)
	await process_frame
	expect(absf(float(app.text_scale) - 1.0) < 0.001, "the text size can go back to 100%")
	var bad: Dictionary = app.text_buttons
	expect(bad.size() == 3, "three text size buttons exist")
	for value in bad:
		expect((bad[value] as Button).custom_minimum_size.y >= 48.0, "text size button is at least 48 px tall")


func _how_to_play(app: Control) -> void:
	var body: Label = _first_label_with(app.how_root, "Patrols move the opposite way")
	expect(body != null, "How to play explains that Patrols move against the swipe")


func _all_at_rest(app: Control) -> bool:
	for tile in app.board.get_child(0).get_children():
		if not (tile as Control).scale.is_equal_approx(Vector2.ONE):
			return false
	return true


func _collect_buttons(node: Node, unnamed: Array) -> void:
	if node is BaseButton and (node as BaseButton).accessibility_name == "":
		unnamed.append(node.name)
	for child in node.get_children():
		_collect_buttons(child, unnamed)


func _collect_small_text(node: Node, out: Array) -> void:
	if node is Label or node is BaseButton:
		var c: Control = node
		if str(node.get("text")) != "" and c.get_theme_font_size("font_size") < 16:
			out.append("%s %d" % [node.name, c.get_theme_font_size("font_size")])
	for child in node.get_children():
		_collect_small_text(child, out)


func _first_label_with(node: Node, needle: String) -> Label:
	if node is Label and (node as Label).text.contains(needle):
		return node
	for child in node.get_children():
		var found: Label = _first_label_with(child, needle)
		if found != null:
			return found
	return null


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


func finish() -> void:
	print("Access: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
