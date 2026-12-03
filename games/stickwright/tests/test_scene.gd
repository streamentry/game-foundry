extends SceneTree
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
	game.tap_edge(dest)
	if game.selected != -1:
		errors += 1
	game.hint()
	if game.selected != source:
		errors += 1
	game.tap_edge(dest)
	if not game.solved or not game.completed.has(game.key()):
		errors += 1
	game.reset()
	if game.solved or game.mask != int(p["mask"]):
		errors += 1
	game.next_round()
	if game.index != 1:
		errors += 1
	game.toggle_daily()
	game.toggle_daily()
	if game.daily or game.index != 1:
		errors += 1
	game.toggle_text()
	var large: bool = game.large
	var second = load("res://scenes/main.tscn").instantiate()
	root.add_child(second)
	await process_frame
	if second.practice != 1 or second.large != large or not second.completed.has("practice:1"):
		errors += 1
	print("Stickwright scene failures: ", errors)
	quit(1 if errors else 0)
