extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var errors := 0
	if game.puzzles.size() != 18 or game.clue.text.is_empty():
		errors += 1
	game.completed.clear()
	game.open_puzzle(0)
	game.show_hint()
	if not game.hint_visible:
		errors += 1
	game.show_choices()
	var p: Dictionary = game.puzzles[game.index]
	var options: Array = game.Rules.ordered_options(p)
	game.choose((options.find(p["answer"]) + 1) % 3)
	if game.locked:
		errors += 1
	game.choose(options.find(p["answer"]))
	if not game.locked:
		errors += 1
	game.next_picture()
	if game.index != 1:
		errors += 1
	game.toggle_daily()
	if not game.daily:
		errors += 1
	game.toggle_daily()
	if game.daily or game.index != 1:
		errors += 1
	game.toggle_text()
	print("Phraseframe scene failures: ", errors)
	quit(1 if errors else 0)
