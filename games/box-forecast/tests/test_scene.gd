extends SceneTree
const Rules = preload("res://scripts/rules.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for i in range(game.rolls().size()):
		game.show_hint()
		game.close_tiles()
	if game.mask != 0 or not game.solved.has(game.progress_key()):
		push_error("failed full game")
		quit(1)
		return
	game.undo()
	if game.mask == 0:
		push_error("undo failed")
		quit(1)
		return
	game.restart()
	game.toggle_daily()
	game.toggle_text()
	if game.mask != 511 or not game.daily:
		push_error("daily reset failed")
		quit(1)
		return
	game.queue_free()
	await process_frame
	print("PASS scene flow")
	quit(0)
