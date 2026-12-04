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
	var ok: bool = check(game.pairs.size() == 1, "first pair")
	game.undo()
	ok = check(game.pairs.is_empty(), "undo") and ok
	for i in range(game.p.solution.size()):
		game.hint()
	ok = check(game.R.solved(game.p,game.pairs), "solved or restored: %s" % str(game.pairs)) and ok
	game.open_board(0)
	ok = check(game.R.solved(game.p,game.pairs), "solved or restored: %s" % str(game.pairs)) and ok
	game.set_reduced_motion(not game.reduced_motion)
	ok = check(game.motion.reduced_motion == game.reduced_motion, "reduce motion setting reaches motion") and ok
	game.set_reduced_motion(false)
	game.toggle_daily()
	ok = check(game.daily, "daily mode") and ok
	game.toggle_daily()
	ok = check(not game.daily and game.index == 0, "practice restoration") and ok
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)

func check(ok: bool, detail: String) -> bool:
	if not ok:
		print("FAIL ",detail)
	return ok
