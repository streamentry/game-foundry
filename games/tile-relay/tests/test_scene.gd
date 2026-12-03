extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	if scene.boards.size() != 24 or scene.cells.size() != 36:
		quit(1)
		return
	var initial: Array = scene.grid.duplicate()
	var pair: Array = scene.boards[scene.index]["solution"][0]
	scene.tap(int(pair[0]))
	scene.tap(int(pair[1]))
	if scene.grid.count(0) != 22:
		quit(1)
		return
	scene.undo()
	if scene.grid != initial:
		quit(1)
		return
	scene.hint()
	if scene.marked.is_empty():
		quit(1)
		return
	scene.toggle_daily()
	scene.toggle_daily()
	if scene.grid != initial:
		quit(1)
		return
	for move in scene.boards[scene.index]["solution"]:
		scene.tap(int(move[0]))
		scene.tap(int(move[1]))
	if scene.grid.count(0) != 36:
		quit(1)
		return
	print("PASS scene moves, undo, hint, modes, clear")
	quit(0)
