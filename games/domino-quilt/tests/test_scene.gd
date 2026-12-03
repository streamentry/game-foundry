extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_board(0)
	game.reset_board()
	var pair = game.p.solution[0]
	game.tap(int(pair[0]))
	game.tap(int(pair[1]))
	var ok: bool = game.pairs.size() == 1
	game.undo()
	ok = ok and game.pairs.is_empty()
	for i in range(game.p.solution.size()):
		game.hint()
	ok = ok and game.R.solved(game.p,game.pairs)
	game.open_board(0)
	ok = ok and game.R.solved(game.p,game.pairs)
	game.toggle_size()
	game.toggle_daily()
	ok = ok and game.daily
	game.toggle_daily()
	ok = ok and not game.daily and game.index == 0
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
