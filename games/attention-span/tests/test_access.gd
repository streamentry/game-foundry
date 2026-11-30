extends SceneTree
## Accessibility checks: every visible control and every board cell has a spoken name
## that updates with the board, reduce motion stops the board pulse, text sizes rebuild
## the screen without losing the run, and labels keep at least 16 px at 100%.
## Run with:
##   godot --headless --path games/attention-span --script res://tests/test_access.gd
const Rules = preload("res://scripts/rules.gd")
const BoardView = preload("res://scripts/board_view.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func cell(tier: int, timer: int = -1) -> Dictionary:
	var value: int = timer
	if value < 0:
		value = 4 if tier <= Rules.NOISE_MAX else 0
	return {"kind": "tile", "tier": tier, "timer": value}


func clip_at(index: int) -> Dictionary:
	var board: Array = []
	for i in 16:
		board.append(null)
	board[index] = cell(1, 6)
	return {"rng": 4242, "pace": "gentle", "board": board, "score": 0, "moves": 0,
		"over": false}


func visible_controls(node: Node, out: Array) -> Array:
	for child in node.get_children():
		if child is Window:
			continue
		if child is Control and (child as Control).is_visible_in_tree():
			if child is BaseButton or child is Label:
				out.append(child)
		visible_controls(child, out)
	return out


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app: Node = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame

	# Every visible button has a spoken name; labels keep the 16 px minimum.
	var nameless: Array = []
	var small: Array = []
	var buttons: int = 0
	for node in visible_controls(app, []):
		if node is BaseButton:
			buttons += 1
			if str(node.accessibility_name) == "":
				nameless.append(node.name)
		elif node is Label and str((node as Label).text) != "":
			if (node as Label).get_theme_font_size("font_size") < 16:
				small.append((node as Label).text)
	expect(buttons >= 10, "the screen has its controls (%d visible buttons)" % buttons)
	expect(nameless.is_empty(), "every visible button has an accessibility name (missing: %s)" % str(nameless))
	expect(small.is_empty(), "every visible label is at least 16 px at 100%% text (small: %s)" % str(small))
	expect(app.undo_button.accessibility_name == "Undo last move", "Undo is named 'Undo last move'")
	expect(app.arrow_buttons[0].accessibility_name == "Swipe left", "arrow buttons are named by direction")

	# Board cells: named with row, column and state.
	app.load_state(clip_at(0))
	await process_frame
	var names: Array = []
	for c in app.board_view.cells:
		names.append((c as Control).accessibility_name)
	var all_named: bool = true
	for n in names:
		if str(n) == "":
			all_named = false
	expect(all_named and names.size() == 16, "every board cell has a spoken name")
	expect(names[0] == "Row 1, column 1: Clip, tier 1, rots in 6 moves", "a clip cell says its countdown (%s)" % names[0])
	expect(names[1] == "Row 1, column 2: empty", "an empty cell says empty (%s)" % names[1])
	app._move("right")
	await process_frame
	expect(app.board_view.cells[3].accessibility_name == "Row 1, column 4: Clip, tier 1, rots in 5 moves",
		"the clip's cell name follows the move (%s)" % app.board_view.cells[3].accessibility_name)
	expect(app.board_view.cells[0].accessibility_name == "Row 1, column 1: empty",
		"the cell it left reads empty after the move")

	# Special states in the spoken names.
	var doom: Dictionary = {"kind": "doom", "tier": 0, "timer": 0}
	expect(BoardView.cell_name(4, doom, "gentle", false) == "Row 2, column 1: Doomscroll, blocked",
		"Doomscroll is named as blocked")
	expect(BoardView.cell_name(0, cell(1, 1), "gentle", false) == "Row 1, column 1: Clip, tier 1, rots in 1 move",
		"a count of one is singular")
	expect(BoardView.cell_name(5, cell(4), "gentle", false) == "Row 2, column 2: Thread, tier 4, no countdown",
		"Thread says it has no countdown")
	expect(BoardView.cell_name(6, cell(6), "gentle", false).contains("focus, pauses the noise beside it"),
		"focus tiles say they pause noise")
	expect(BoardView.cell_name(7, cell(2, 3), "gentle", true) == "Row 2, column 4: Meme, tier 2, rots in 3 moves, paused by focus",
		"a paused noise tile says paused by focus")

	# Focus pauses the noise beside it, and the cell name says so.
	var focus_board: Array = clip_at(0)["board"]
	focus_board[1] = cell(5)
	focus_board[0] = cell(1, 4)
	app.load_state({"rng": 9, "pace": "gentle", "board": focus_board, "score": 0, "moves": 0, "over": false})
	await process_frame
	expect(app.board_view.cells[0].accessibility_name.ends_with("paused by focus"),
		"a noise tile beside a focus tile is named as paused (%s)" % app.board_view.cells[0].accessibility_name)

	# Reduce motion: the pulse does not run, and the normal path does.
	app.board_view.reduced_motion = true
	var target: Control = app.board_view.cells[2]
	target.scale = Vector2.ONE
	app.board_view.pulse([2])
	expect(target.scale == Vector2.ONE, "reduce motion: a changed cell does not pulse")
	app.board_view.reduced_motion = false
	app.board_view.pulse([2])
	expect(target.scale == Vector2(1.07, 1.07), "normal motion: a changed cell starts its pulse")
	await create_timer(0.4).timeout
	expect(target.scale == Vector2.ONE, "the pulse ends at exactly its rest scale (%s)" % str(target.scale))
	app.board_view.reduced_motion = false

	# Text size: the screen rebuilds, the run stays, and the choice is saved.
	app.load_state(clip_at(5))
	app._persist()
	await process_frame
	var before: String = JSON.stringify(app.state)
	app.qa_set_text_scale(1.5)
	await process_frame
	expect(is_equal_approx(app.text_scale, 1.5), "Text size 150% takes effect")
	expect(app.text_option.selected == 2, "the Text size selector shows 150%")
	expect(JSON.stringify(app.state) == before, "changing text size keeps the run")
	expect(app.board_view.cells.size() == 16 and app.arrow_buttons.size() == 4, "the rebuilt screen has every cell and arrow")
	expect(is_equal_approx(float(Progress.load_saved()["text_scale"]), 1.5), "Text size 150% is saved")
	var fonts_ok: bool = true
	for node in visible_controls(app, []):
		if node is Label and str((node as Label).text) != "":
			if (node as Label).get_theme_font_size("font_size") < 20:
				fonts_ok = false
	expect(fonts_ok, "labels grow at 150% text")
	app.qa_set_text_scale(1.0)
	await process_frame
	expect(is_equal_approx(app.text_scale, 1.0) and app.text_option.selected == 0, "Text size returns to 100%")

	# Reduce motion persists through the normal toggle.
	app._on_reduce_toggled(true)
	expect(app.board_view.reduced_motion and bool(Progress.load_saved()["reduced_motion"]), "reduce motion is saved")
	app._on_reduce_toggled(false)

	app.queue_free()
	await process_frame
	_cleanup()
	print("Access: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
