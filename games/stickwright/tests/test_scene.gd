extends SceneTree
const Rules = preload("res://scripts/rules.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var errors := 0
	if game.puzzles.size() != 24 or game.board.buttons.size() != 24:
		quit(1)
		return
	game.load_round(0)
	var p: Dictionary = game.puzzles[0]
	var source := int(p["solution"][0])
	var dest := int(p["solution"][1])
	game.set_reduced_motion(true)
	game.tap_edge(dest)
	if game.selected != -1:
		errors += 1
	game.hint()
	if game.selected != source:
		errors += 1
	game.tap_edge(dest)
	if not game.solved or not game.completed.has(game.key()):
		errors += 1
	if not game.board.show_squares or game.board.revealed != int(p["target"]):
		errors += 1
	game.reset()
	if game.solved or game.mask != int(p["mask"]):
		errors += 1
	var squares_toggle: Button = game.find_child("ShowSquaresToggle", true, false)
	if squares_toggle == null:
		errors += 1
	else:
		squares_toggle.button_pressed = true
		if game.board.revealed != Rules.count_squares(game.mask):
			errors += 1
	game.next_round()
	if game.index != 1:
		errors += 1
	game.toggle_daily()
	game.toggle_daily()
	if game.daily or game.index != 1:
		errors += 1
	game.set_reduced_motion(true)
	game.load_round(0)
	game.hint()
	if game.selected != source or game.board.hint_dest != -1 or game.hint_button.text != "Show where it goes":
		errors += 1
	game.hint()
	if game.board.hint_dest != dest:
		errors += 1
	game.reset()
	if game.board.hint_dest != -1 or game.hint_step != 0:
		errors += 1
	var base_mask := int(p["mask"])
	var target := int(p["target"])
	var wrong_s := -1
	var wrong_d := -1
	for a in range(24):
		for b in range(24):
			var moved := Rules.move(base_mask, a, b)
			if wrong_s < 0 and moved >= 0 and Rules.count_squares(moved) != target:
				wrong_s = a
				wrong_d = b
	if wrong_s < 0:
		errors += 1
	else:
		game.tap_edge(wrong_s)
		game.tap_edge(wrong_d)
		if game.tried.size() != 1 or game.mask != base_mask or game.solved or not game.status.text.contains("marked with an x"):
			errors += 1
		game.tap_edge(wrong_s)
		if game.board.tried_from != [wrong_d]:
			errors += 1
		game.tap_edge(wrong_s)
		if not game.board.tried_from.is_empty():
			errors += 1
		game.reset()
		if not game.tried.is_empty():
			errors += 1
	game.load_round(1)
	game.set_reduced_motion(true)
	var second = load("res://scenes/main.tscn").instantiate()
	root.add_child(second)
	await process_frame
	if second.practice != 1 or second.motion.reduced_motion != true or not second.completed.has("practice:1"):
		errors += 1
	# Workshop shelf: 24 tiles, solved style, practice count, tile navigation and touch size.
	var shelf: GridContainer = second.find_child("Shelf", true, false)
	if shelf == null or shelf.get_child_count() != 24:
		errors += 1
	else:
		var solved_tile: Button = null
		for i in range(24):
			if second.completed.has("practice:%d" % int(second.puzzles[i]["id"])):
				solved_tile = shelf.get_child(i)
				break
		if solved_tile == null:
			errors += 1
		else:
			var solved_box := solved_tile.get_theme_stylebox("normal") as StyleBoxFlat
			if solved_box == null or solved_box.bg_color != Color("#233F40"):
				errors += 1
		var counted := 0
		for k in second.completed.keys():
			if str(k).begins_with("practice:"):
				counted += 1
		if second.shelf_counts().x != counted:
			errors += 1
		second.toggle_daily()
		if not second.daily:
			errors += 1
		shelf.get_child(4).pressed.emit()
		if second.index != 4 or second.daily:
			errors += 1
		await process_frame
		for tile in shelf.get_children():
			if (tile as Control).size.x < 44 or (tile as Control).size.y < 44:
				errors += 1
	var summary: Label = second.find_child("ShelfSummary", true, false)
	if summary == null or not summary.text.contains("of 24 squared"):
		errors += 1
	print("Stickwright scene failures: ", errors)
	quit(1 if errors else 0)
