extends SceneTree
const Rules = preload("res://scripts/rules.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://box_forecast_v1.cfg"))
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for i in range(game.rolls().size()):
		game.show_hint()
		game.show_hint()
		game.close_tiles()
	if game.mask != 0 or not game.solved.has(game.progress_key()):
		push_error("failed full game")
		quit(1)
		return
	var ticks := PackedStringArray()
	for r in game.rolls():
		ticks.append("✓")
	if game.roll_label.text != "Rolls: " + " · ".join(ticks) + " — done":
		push_error("forecast should tick every roll at the end")
		quit(1)
		return
	game.undo()
	if game.mask == 0:
		push_error("undo failed")
		quit(1)
		return
	game.restart()
	game.show_hint()
	if game.selected != 0 or not game.note.contains(" of ") or game.hint_stage != 1:
		push_error("first hint press should only report safe count")
		quit(1)
		return
	game.show_hint()
	var move: int = game.selected
	if Rules.tile_sum(move) != int(game.rolls()[game.step]) or (move & game.mask) != move or Rules.count(game.mask ^ move, game.rolls(), game.step + 1, {}) <= 0:
		push_error("second hint press should select a safe group")
		quit(1)
		return
	game.restart()
	if game.ledger_label.text != "Closed: nothing yet" or not game.roll_label.text.contains("[" + str(int(game.rolls()[0])) + "]"):
		push_error("ledger or forecast wrong at restart")
		quit(1)
		return
	game.show_hint()
	game.show_hint()
	game.close_tiles()
	var closed_text: String = game.tiles_text(game.history[0])
	if not game.ledger_label.text.contains("→") or not game.ledger_label.text.contains(closed_text) or not game.roll_label.text.contains("✓") or not game.roll_label.text.contains("[" + str(int(game.rolls()[1])) + "]"):
		push_error("ledger or forecast wrong after closing a group")
		quit(1)
		return
	game.undo()
	if game.ledger_label.text != "Closed: nothing yet":
		push_error("undo should clear the ledger entry")
		quit(1)
		return
	if game.tiles_text(0b100000100) != "3 + 9":
		push_error("tiles_text should list ascending tile numbers")
		quit(1)
		return
	game.restart()
	game.show_hint()
	game.tap_tile(0)
	if game.hint_stage != 0:
		push_error("tile tap should reset hint stage")
		quit(1)
		return
	game.restart()
	game.toggle_daily()
	game.toggle_text()
	if game.mask != 511 or not game.daily:
		push_error("daily reset failed")
		quit(1)
		return
	for large_state in [false, true]:
		game.large = large_state
		game.refresh()
		if min_font_size(game) < 16:
			push_error("text below 16 px")
			quit(1)
			return
		if game.ledger_label.get_theme_font_size("font_size") != (22 if large_state else 19):
			push_error("ledger font size wrong")
			quit(1)
			return
	game.large = false
	game.refresh()
	game.queue_free()
	await process_frame
	var resume_error := await check_resume()
	if not resume_error.is_empty():
		push_error(resume_error)
		quit(1)
		return
	var reward_error := await check_reward()
	if not reward_error.is_empty():
		push_error(reward_error)
		quit(1)
		return
	var journey_error := await check_journey()
	if not journey_error.is_empty():
		push_error(journey_error)
		quit(1)
		return
	print("PASS scene flow")
	quit(0)

func open_game() -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	return game

func close_game(game: Node) -> void:
	game.queue_free()
	await process_frame

func check_resume() -> String:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://box_forecast_v1.cfg"))
	var first = await open_game()
	first.show_hint()
	first.show_hint()
	first.close_tiles()
	if first.step != 1 or first.history.size() != 1:
		return "resume setup did not close one group"
	var mask_before: int = first.mask
	var history_before: Array = first.history.duplicate()
	await close_game(first)
	var second = await open_game()
	if second.step != 1 or second.mask != mask_before or second.history != history_before or not second.ledger_label.text.contains("→"):
		return "launch did not resume the unfinished board"
	second.toggle_daily()
	second.toggle_daily()
	if second.daily or second.step != 1 or second.mask != mask_before:
		return "returning from the daily puzzle should resume the practice board"
	second.restart()
	await close_game(second)
	var third = await open_game()
	if third.step != 0 or third.mask != 511:
		return "restart should clear the stored board"
	var key: String = third.progress_key()
	await close_game(third)
	var cfg := ConfigFile.new()
	if cfg.load("user://box_forecast_v1.cfg") != OK:
		return "save file missing after restart"
	cfg.set_value("state", "board_key", key)
	cfg.set_value("state", "board_history", [999])
	cfg.save("user://box_forecast_v1.cfg")
	var corrupt = await open_game()
	if corrupt.step != 0 or corrupt.mask != 511 or not corrupt.history.is_empty():
		return "invalid stored history should start a fresh board"
	await close_game(corrupt)
	cfg.load("user://box_forecast_v1.cfg")
	if cfg.get_value("state", "board_key", "") != "" or not (cfg.get_value("state", "board_history", []) as Array).is_empty():
		return "invalid stored board should be cleared from the save"
	var legacy := ConfigFile.new()
	legacy.set_value("state", "version", 1)
	legacy.set_value("state", "solved", {})
	legacy.set_value("state", "practice", 0)
	legacy.set_value("state", "large", false)
	legacy.save("user://box_forecast_v1.cfg")
	var old_save = await open_game()
	if old_save.step != 0 or old_save.mask != 511:
		return "old save format should load with a fresh board"
	await close_game(old_save)
	return ""

func solve_board(game: Node) -> void:
	for i in range(game.rolls().size()):
		game.show_hint()
		game.show_hint()
		game.close_tiles()

func check_reward() -> String:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://box_forecast_v1.cfg"))
	var game = await open_game()
	if game.plaque.visible or game.reduce_motion:
		return "plaque should be hidden and reduce motion off at start"
	solve_board(game)
	if not game.plaque.visible:
		return "a perfect zero should show the plaque"
	if game.plaque_tween == null:
		return "plaque should animate when reduce motion is off"
	await game.plaque_tween.finished
	if game.plaque.scale != Vector2.ONE or game.plaque.modulate.a != 1.0:
		return "plaque should settle at scale one and full alpha"
	game.undo()
	if game.plaque.visible:
		return "undo should hide the plaque"
	game.toggle_motion()
	if not game.reduce_motion or game.reduce_button.text != "Reduce motion: on":
		return "reduce motion toggle should turn on and relabel"
	game.restart()
	solve_board(game)
	if not game.plaque.visible or game.plaque.scale != Vector2.ONE or game.plaque.modulate.a != 1.0 or game.plaque_tween != null:
		return "reduce motion should show the plaque at rest with no tween"
	var lid := game.tiles[0].get_theme_stylebox("disabled") as StyleBoxFlat
	if lid == null or lid.border_width_left != 2 or lid.border_color != Color("#b47b3e"):
		return "closed tiles should have a brass lid border"
	game.undo()
	if game.plaque.visible:
		return "undo should hide the plaque under reduce motion"
	await close_game(game)
	var reopened = await open_game()
	if not reopened.reduce_motion:
		return "reduce motion should persist across a scene reload"
	reopened.toggle_motion()
	await close_game(reopened)
	var third = await open_game()
	if third.reduce_motion:
		return "reduce motion off should persist across a scene reload"
	await close_game(third)
	var legacy := ConfigFile.new()
	legacy.set_value("state", "version", 1)
	legacy.set_value("state", "solved", {})
	legacy.set_value("state", "practice", 0)
	legacy.set_value("state", "large", false)
	legacy.save("user://box_forecast_v1.cfg")
	var old_save = await open_game()
	if old_save.reduce_motion:
		return "old save without reduce_motion should load with it off"
	old_save.reduce_motion = false
	old_save.save_progress()
	await close_game(old_save)
	return ""

func check_journey() -> String:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://box_forecast_v1.cfg"))
	var game = await open_game()
	var first_name := str(game.puzzles[0]["name"])
	if game.practice_solved_count() != 0 or not game.subtitle.text.contains(first_name) or not game.subtitle.text.contains("of 24 solved"):
		return "fresh practice subtitle should show the first name and zero solved"
	solve_board(game)
	if game.practice_solved_count() != 1 or not game.subtitle.text.contains("1 of 24 solved") or not game.subtitle.text.contains("solved before"):
		return "solving a board should raise the solved count by one"
	await close_game(game)
	return ""

func min_font_size(node: Node) -> int:
	var smallest := 999
	if node is Label or node is Button:
		smallest = (node as Control).get_theme_font_size("font_size")
	for child in node.get_children():
		smallest = mini(smallest, min_font_size(child))
	return smallest
