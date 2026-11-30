extends SceneTree
## Every tile line must fit its cell at 100%, 125% and 150% text, with at least 6 px
## spare, because device font metrics run slightly wider than desktop. Each line is
## measured with Font.get_string_size against the width the layout gave its label.
## Cells must also not widen past their set width (a too-long line would do that).
## Run with:
##   godot --headless --path games/attention-span --script res://tests/test_fit.gd
const Rules = preload("res://scripts/rules.gd")
const BoardView = preload("res://scripts/board_view.gd")
const SPARE: float = 6.0
var checks: int = 0
var failures: int = 0
var lines_checked: int = 0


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


## One board holding every tile kind: each tier, Doomscroll, a paused noise tile,
## a 6-move countdown and an empty cell.
func every_kind_board() -> Array:
	var board: Array = []
	for i in 16:
		board.append(null)
	board[0] = {"kind": "doom", "tier": 0, "timer": 0}
	board[1] = cell(1, 6)
	board[2] = cell(1, 1)
	board[3] = cell(2, 3)
	board[4] = cell(3, 2)
	board[5] = cell(4)
	board[6] = cell(5)
	board[7] = cell(6)
	board[8] = cell(7)
	board[9] = cell(8)
	board[10] = cell(2, 1)
	return board


## Walks a cell and checks every Label in it against the width its layout gave it.
func check_labels(where: String, node: Node, scale: float) -> void:
	for child in node.get_children():
		if child is Label:
			var label := child as Label
			if label.text == "":
				continue
			var font: Font = label.get_theme_font("font")
			var px: int = label.get_theme_font_size("font_size")
			var need: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			lines_checked += 1
			expect(need + SPARE <= label.size.x,
				"%s at %d%%: \"%s\" needs %.1f px + %d spare, has %.1f" % [where, roundi(scale * 100.0),
				label.text, need, int(SPARE), label.size.x])
			expect(px >= 16, "%s at %d%%: \"%s\" is %d px (min 16)" % [where, roundi(scale * 100.0), label.text, px])
		check_labels(where, child, scale)


func _run() -> void:
	for scale in [1.0, 1.25, 1.5]:
		var board := BoardView.new()
		board.font_scale = scale
		board.build()
		root.add_child(board)
		await process_frame
		board.show_board(every_kind_board(), "gentle")
		await process_frame
		await process_frame
		for i in board.cells.size():
			var c: PanelContainer = board.cells[i]
			expect(c.size.x <= BoardView.CELL_SIZE.x + 0.5,
				"cell %d at %d%% keeps its %d px width (is %.1f)" % [i, roundi(scale * 100.0), int(BoardView.CELL_SIZE.x), c.size.x])
			check_labels("cell %d" % i, c, scale)
		board.queue_free()
		await process_frame
	expect(lines_checked > 60, "the test measured every tile line (%d lines)" % lines_checked)
	print("Fit: %d checks, %d failures, %d lines measured" % [checks, failures, lines_checked])
	quit(0 if failures == 0 else 1)
