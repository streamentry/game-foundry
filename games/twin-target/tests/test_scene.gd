extends SceneTree
const R = preload("res://rules.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://twin_target_v1.cfg"))
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var failures := 0
	if game.hands.size() != 24:
		quit(1)
		return
	game.index = 0
	game.target = 0
	game.reset_hand()
	game.tap_card(0)
	game.tap_op("+")
	game.tap_card(1)
	if game.values.size() != 3:
		failures += 1
	game.undo()
	if game.values.size() != 4:
		failures += 1
	for t in range(2):
		game.select_target(t)
		var route := R.solve(game.values, game.goal())
		for m in route.slice(0, 3):
			game.tap_card(m["i"])
			game.tap_op(m["op"])
			game.tap_card(m["j"])
		if not game.solved or not game.completed.has(game.key(t)):
			failures += 1
	if not game.mode_label.text.ends_with("2 of 48 targets"):
		print("FAIL: journey should count both live-solved targets, got ", game.mode_label.text)
		failures += 1
	game.toggle_size()
	game.toggle_mode()
	if not game.daily or game.values.size() != 4:
		failures += 1
	game.queue_free()
	print("Twin Target scene failures: ", failures)
	quit(1 if failures else 0)
