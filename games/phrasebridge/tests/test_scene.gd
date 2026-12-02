extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	if game.puzzles.size() != 21:
		printerr("FAIL load")
		quit(1)
		return
	game._open("practice")
	game.complete = false
	game._reset()
	var answer: Array = game._p().answer
	game._tap_slot(2)
	game._tap_bank(game._p().bank.find(answer[2]))
	game._undo()
	if game.slots != ["", "", ""]:
		printerr("FAIL undo")
		quit(1)
		return
	game._hint()
	if game.slots[0] != answer[0] or game.hints < 1:
		printerr("FAIL hint")
		quit(1)
		return
	for i in range(1, 3):
		game._tap_slot(i)
		game._tap_bank(game._p().bank.find(answer[i]))
	game._check()
	if not game.complete:
		printerr("FAIL complete")
		quit(1)
		return
	game._open("daily")
	game._open("practice")
	if not game.complete or game.slots != answer:
		printerr("FAIL resume")
		quit(1)
		return
	print("PASS scene interaction, hint, undo, completion and saved session")
	quit(0)
