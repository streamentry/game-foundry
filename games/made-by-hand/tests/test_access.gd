extends SceneTree
## Accessibility and comfort checks: every visible control and every board cell has
## a name, names follow the board, a Slop never reveals itself unless the tell is
## Labeled, reduce motion stops the pulse, the keyboard moves tiles, and text and
## targets stay large at 100% and 150%.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Main = preload("res://scripts/main.gd")
const TileView = preload("res://scripts/tile_view.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	call_deferred("_run")


func _visible_controls(node: Node, out: Array) -> Array:
	for child in node.get_children():
		if child is Control and (child as Control).is_visible_in_tree():
			out.append(child)
		_visible_controls(child, out)
	return out


## Every visible button has an accessible name and a 48 px target after layout.
func _check_buttons(app: Node, where: String) -> void:
	var missing: int = 0
	var small: int = 0
	for item in _visible_controls(app, []):
		if item is BaseButton:
			if str(item.accessibility_name) == "":
				missing += 1
			if item.size.x < 48.0 or item.size.y < 48.0:
				small += 1
	expect(missing == 0, "%s: every visible button has an accessible name (%d missing)" % [where, missing])
	expect(small == 0, "%s: every visible button is at least 48 px (%d smaller)" % [where, small])


func _check_cells(app: Node, where: String) -> void:
	var unnamed: int = 0
	for cell in app.cells:
		if str(cell.accessibility_name) == "":
			unnamed += 1
	expect(unnamed == 0, "%s: every board cell has a name (%d unnamed)" % [where, unnamed])


func _check_labels(app: Node, where: String, minimum: int) -> void:
	var small: int = 0
	for item in _visible_controls(app, []):
		if item is Label and str((item as Label).text) != "":
			if item.get_theme_font_size("font_size") < minimum:
				small += 1
	expect(small == 0, "%s: every label is at least %d px (%d smaller)" % [where, minimum, small])


func _set_cell(app: Node, index: int, tile: Variant) -> void:
	var board: Array = app.state["board"]
	board[index] = tile
	app.refresh()


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame

	_check_buttons(app, "100%")
	_check_cells(app, "100%")
	_check_labels(app, "100%", 16)

	# A board cell's name is row, column and tile, and it changes after a move.
	_set_cell(app, 0, Rules.make_tile("real", 1))
	_set_cell(app, 1, null)
	_set_cell(app, 2, null)
	_set_cell(app, 3, null)
	# The app opens on a random board, so clear the corner this check reads.
	_set_cell(app, 15, null)
	expect(app.cells[0].accessibility_name == "Row 1, column 1: Sketch, tier 1", "cell name gives row, column and tile")
	expect(app.cells[15].accessibility_name == "Row 4, column 4: empty" or app.cells[15].accessibility_name.ends_with("empty"), "an empty cell is named empty")
	var before_name: String = app.cells[0].accessibility_name
	expect(app.move("right"), "a right move changes the board for the name test")
	expect(app.cells[3].accessibility_name == "Row 1, column 4: Sketch, tier 1", "the cell name follows the tile after a move")
	# A spawn can land in the vacated cell, so check the name against what is there now.
	if app.state["board"][0] == null:
		expect(app.cells[0].accessibility_name.ends_with("empty") and app.cells[0].accessibility_name != before_name,
			"the old cell name changes after the tile moves")
	else:
		expect(app.cells[0].accessibility_name.begins_with("Row 1, column 1: "),
			"a tile spawned into the vacated cell is named")

	# A Slop reads exactly like a real tile unless the tell is Labeled.
	app.set_tell(0)
	_set_cell(app, 5, Rules.make_tile("slop", 2))
	var subtle_name: String = app.cells[5].accessibility_name
	expect(subtle_name == "Row 2, column 2: Zine, tier 2", "a Subtle Slop is named like a real tile (%s)" % subtle_name)
	app.set_tell(1)
	expect(app.cells[5].accessibility_name == "Row 2, column 2: Zine, tier 2", "a Clear Slop is named like a real tile")
	app.set_tell(2)
	expect(app.cells[5].accessibility_name == "Row 2, column 2: Zine, tier 2, marked AI?", "a Labeled Slop says it is marked AI?")
	app.set_tell(0)
	var real_name: String = app.cells[6].accessibility_name
	_set_cell(app, 6, Rules.make_tile("real", 2))
	expect(app.cells[6].accessibility_name == "Row 2, column 3: Zine, tier 2", "a real tier 2 tile reads Zine, tier 2 (%s, was %s)" % [app.cells[6].accessibility_name, real_name])

	# Reduce motion: no pulse on a changed tile. Motion on: the changed tile starts smaller.
	await create_timer(0.4).timeout
	app.set_reduce(true)
	_set_cell(app, 0, Rules.make_tile("real", 1))
	_set_cell(app, 1, null)
	app.move("right")
	var still: bool = true
	for cell in app.cells:
		if cell.scale != Vector2.ONE:
			still = false
	expect(still, "with reduce motion on, no tile pulses")
	app.set_reduce(false)
	await create_timer(0.4).timeout
	_set_cell(app, 0, Rules.make_tile("real", 1))
	_set_cell(app, 1, null)
	app.state["over"] = false
	var pulsed: bool = false
	var board_before: Array = app.state["board"].duplicate(true)
	if app.move("right"):
		for i in range(app.cells.size()):
			if not Rules.same_tile(board_before[i], app.state["board"][i]) and app.cells[i].scale.x < 1.0:
				pulsed = true
	expect(pulsed, "with reduce motion off, a changed tile starts its pulse")
	# A press during the pulse is applied at once, not lost behind the animation.
	expect(app.move("left"), "a move made while the pulse runs is applied at once")
	await create_timer(0.4).timeout
	var rested: bool = true
	for cell in app.cells:
		if cell.scale != Vector2.ONE:
			rested = false
	expect(rested and app.board_tray.modulate == Color.WHITE, "every pulse ends at rest (scale 1, tray white)")

	# Keyboard: an arrow key moves the board.
	_set_cell(app, 0, Rules.make_tile("real", 1))
	_set_cell(app, 1, null)
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	key.pressed = true
	var moves_before: int = int(app.state["moves"])
	root.push_input(key)
	expect(int(app.state["moves"]) == moves_before + 1, "the right arrow key moves the board")

	# Larger text: every control keeps its name, target and label size.
	app.qa_set_text_scale(1.5)
	await process_frame
	await process_frame
	_check_buttons(app, "150%")
	_check_cells(app, "150%")
	_check_labels(app, "150%", 24)
	expect(app.cells.size() == Rules.CELLS, "150%: the board still has sixteen cells")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Access: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
