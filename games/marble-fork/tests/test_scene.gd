extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.open_board(0)
	var m = scene.R.hint(scene.board,scene.R.TARGETS[0],{})
	scene.tap(m.x)
	scene.tap(m.y)
	var ok: bool = scene.board == (1 << scene.R.TARGETS[0]) and scene.done.has(scene.key(0))
	scene.change_target(1)
	m = scene.R.hint(scene.board,scene.R.TARGETS[1],{})
	scene.tap(m.x)
	scene.tap(m.y)
	ok = ok and scene.done.has(scene.key(1))
	scene.undo()
	ok = ok and scene.board == scene.R.BOARDS[0]
	scene.queue_free()
	await process_frame
	quit(0 if ok else 1)
