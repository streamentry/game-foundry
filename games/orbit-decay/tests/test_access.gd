extends SceneTree
## Accessibility names: every visible button and every board cell has a non-empty name, the cell
## names describe their contents and follow the board, and reduce motion skips the orbit sweep.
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


func _initialize() -> void:
	call_deferred("_run")


func _walk(node: Node, out: Array) -> void:
	out.append(node)
	for child in node.get_children():
		_walk(child, out)


func _run() -> void:
	Progress.remove_files()
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	var nodes: Array = []
	_walk(app, nodes)
	var visible_buttons: int = 0
	var unnamed: Array = []
	for n in nodes:
		if n is BaseButton and n.is_visible_in_tree():
			visible_buttons += 1
			if String(n.accessibility_name).strip_edges() == "":
				unnamed.append(String(n.name))
	expect(visible_buttons >= 9, "the main screen shows its buttons (%d)" % visible_buttons)
	expect(unnamed.is_empty(), "every visible button has an accessibility name (missing: %s)" % str(unnamed))
	var cells: Array = []
	for child in app.board.get_children():
		if child is Control:
			cells.append(child)
	expect(cells.size() == Rules.CELLS, "the board exposes one node per cell (%d)" % cells.size())
	var empty_names: int = 0
	for c in cells:
		if String(c.accessibility_name).strip_edges() == "":
			empty_names += 1
	expect(empty_names == 0, "every board cell has a non-empty accessibility name")
	expect(BoardView.describe_cell(20, 5) == "Ring 2 (high), sector 5: Station, tier 5", "a tier cell is named with ring, sector and tier")
	expect(BoardView.describe_cell(0, 0) == "Ring 0 (low), sector 1: empty", "an empty cell is named empty")
	expect(BoardView.describe_cell(9, Rules.DEBRIS) == "Ring 1 (middle), sector 2: Debris", "debris is named")
	expect(BoardView.describe_cell(7, Rules.BROOM) == "Ring 0 (low), sector 8: Laser Broom", "a laser broom is named")
	# A move that changes cells changes their names.
	var layout: Array = []
	for i in Rules.CELLS:
		layout.append(0)
	layout[0] = 1
	layout[16] = 2
	app.state = Rules.state_from_cells(layout, 5)
	app.undo_stack.clear()
	app._refresh()
	var before: Array = _names(cells)
	expect(String(before[0]).ends_with("tier 1") and String(before[16]).ends_with("tier 2"), "cell names show the tiles")
	app._move("left")
	var after: Array = _names(cells)
	var changed: int = 0
	for i in before.size():
		if before[i] != after[i]:
			changed += 1
	expect(changed > 0, "cell names change after a move that changes the board (%d changed)" % changed)
	expect(String(after[6]).ends_with("tier 1"), "the rotated tile's new cell (low ring, sector 7) is named")
	# Reduce motion: no orbit sweep; the board is drawn at its final turn.
	app.reduce_check.button_pressed = true
	await process_frame
	expect(app.reduce_motion, "the reduce motion switch turns the setting on")
	app._move("right")
	expect(is_equal_approx(app.board.progress, 0.0), "reduce motion skips the orbit sweep")
	app.reduce_check.button_pressed = false
	await process_frame
	app._move("right")
	expect(is_equal_approx(app.board.progress, 1.0) or app.board.progress > 0.0, "without reduce motion the orbit sweep runs")
	app.queue_free()
	await process_frame
	Progress.remove_files()
	print("Access: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _names(cells: Array) -> Array:
	var out: Array = []
	for c in cells:
		out.append(String(c.accessibility_name))
	return out
