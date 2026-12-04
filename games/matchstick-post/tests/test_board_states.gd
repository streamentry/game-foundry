extends SceneTree
const Board = preload("res://scripts/board.gd")

func _initialize() -> void:
	var failures := 0
	var solid: String = Board.slot_style(true,false,false)["shape"]
	var dashed: String = Board.slot_style(false,false,false)["shape"]
	var lifted: String = Board.slot_style(true,true,false)["shape"]
	var solved: String = Board.slot_style(true,false,true)["shape"]
	var shapes := {solid: true, dashed: true, lifted: true, solved: true}
	if shapes.size() != 4 or solid != "solid" or dashed != "dashed" or lifted != "lifted" or solved != "solved":
		failures += 1
	var combos := [[true,false,false],[false,false,false],[true,true,false],[true,false,true],[false,true,false],[false,true,true]]
	for c in combos:
		var style: Dictionary = Board.slot_style(c[0],c[1],c[2])
		var col: Color = style["color"]
		if Board.contrast(col,Board.PAPER) < 3.0:
			failures += 1
	if Board.contrast(Color("#443529"),Board.PAPER) < 4.5:
		failures += 1
	if Board.contrast(Color("#24644b"),Board.PAPER) < 4.5:
		failures += 1
	var board = Board.new()
	root.add_child(board)
	board.size = Vector2(390,180)
	board.digits = [1,2,3]
	board.success = false
	board.source = 2
	board.queue_redraw()
	await process_frame
	await process_frame
	board.success = true
	board.queue_redraw()
	await process_frame
	await process_frame
	if board.custom_minimum_size.y < 180.0:
		failures += 1
	print("Board state failures: ", failures)
	quit(1 if failures else 0)
