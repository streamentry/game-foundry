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
	# Ruled-out options: wrong guesses stay disabled and cannot be re-tapped.
	game.completed.clear()
	game.calm = false
	game.open_puzzle(0)
	game.show_choices()
	p = game.puzzles[0]
	options = game.Rules.ordered_options(p)
	var wrong := (options.find(p["answer"]) + 1) % 3
	game.choose(wrong)
	if game.ruled_out.size() != 1 or game.ruled_out[0] != options[wrong]:
		errors += 1
	var wrong_button: Button = game.answer_buttons[wrong]
	if not wrong_button.disabled or not wrong_button.text.begins_with("✗"):
		errors += 1
	game.choose(wrong)
	if game.ruled_out.size() != 1 or game.stamp.visible:
		errors += 1
	# Fresh solve with calm off: stamp starts small and transparent, then settles.
	game.choose(options.find(p["answer"]))
	if not game.locked or not game.stamp.visible or game.stamp.modulate.a != 0.0:
		errors += 1
	game.settle_stamp()
	if game.stamp.scale != Vector2.ONE or game.stamp.modulate.a != 1.0:
		errors += 1
	if game.caption.text.contains(" read") == false:
		errors += 1
	# Opening an unsolved picture hides the stamp and clears ruled-out options.
	game.open_puzzle(1)
	if game.stamp.visible or not game.ruled_out.is_empty() or game.locked:
		errors += 1
	# Calm motion: a solve settles immediately.
	game.calm = true
	game.show_choices()
	p = game.puzzles[1]
	options = game.Rules.ordered_options(p)
	game.choose(options.find(p["answer"]))
	if game.stamp.scale != Vector2.ONE or game.stamp.modulate.a != 1.0:
		errors += 1
	game.calm = false
	# Toggle persists and flips.
	var calm_before: bool = game.calm
	game.toggle_calm()
	if game.calm == calm_before:
		errors += 1
	game.toggle_calm()
	print("Phraseframe scene failures: ", errors)
	quit(1 if errors else 0)
