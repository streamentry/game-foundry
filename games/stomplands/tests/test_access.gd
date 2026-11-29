extends SceneTree
## Accessibility names: every button and every board cell has a name, cell names
## follow the board, and a Giant is described once. Prints "Access: N checks, M failures".
const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Access = preload("res://scripts/access.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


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


func cell_nodes(app) -> Array:
	var out: Array = []
	for child in app.board.get_children():
		if child is Control and String(child.name).begins_with("Cell"):
			out.append(child)
	return out


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	var nodes: Array = []
	collect(app, nodes)
	var buttons: int = 0
	var unnamed: int = 0
	for node in nodes:
		if node is BaseButton:
			buttons += 1
			if String(node.accessibility_name).strip_edges() == "":
				unnamed += 1
				push_error("button without a name: %s" % node.name)
	expect(buttons >= 9, "the screen has its controls (%d buttons found)" % buttons)
	expect(unnamed == 0, "every button, check box and option has an accessibility name (%d unnamed)" % unnamed)

	var cells: Array = cell_nodes(app)
	expect(cells.size() == Codes.CELLS, "every board cell has an accessible node (%d)" % cells.size())
	var empty_names: int = 0
	for cell in cells:
		if String(cell.accessibility_name).strip_edges() == "":
			empty_names += 1
	expect(empty_names == 0, "every board cell has a non-empty name (%d empty)" % empty_names)

	app.state = Rules.custom(one_hut_at(0))
	app._refresh()
	await process_frame
	expect(String(cells[0].accessibility_name) == "Row 1, column 1: Hut, tier 1", "a Hut cell says its row, column, name and tier")
	expect(String(cells[1].accessibility_name) == "Row 1, column 2: empty", "an empty cell says empty")
	app._move("right")
	await process_frame
	cells = cell_nodes(app)
	expect(String(cells[0].accessibility_name) == "Row 1, column 1: empty", "a cell name changes after a move empties it")
	expect(String(cells[4].accessibility_name) == "Row 1, column 5: Hut, tier 1", "a cell name changes after a move fills it")

	var giant_cells: Array = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var names: Array = Access.cell_names(Rules.custom(giant_cells, [{"r": 1, "c": 0, "power": 4, "wild": false}]))
	expect(names[5] == "Row 2, column 1: Your Giant, power 4, rows 2-3, columns 1-2", "the Giant's anchor cell describes the whole Giant")
	expect(names[6] == "Row 2, column 2: part of Your Giant", "a covered cell says it is part of the Giant")
	expect(names[10] == "Row 3, column 1: part of Your Giant", "a lower covered cell says it is part of the Giant")
	var described: int = 0
	for name in names:
		if String(name).find("power 4") >= 0:
			described += 1
	expect(described == 1, "the Giant is described once, not on every covered cell (%d)" % described)
	var wild: Array = Access.cell_names(Rules.custom(giant_cells, [{"r": 0, "c": 3, "power": 3, "wild": true}]))
	expect(wild[3] == "Row 1, column 4: Wild Giant, power 3, rows 1-2, columns 4-5", "a Wild Giant is named with its own title")

	app.queue_free()
	await process_frame
	print("Access: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
