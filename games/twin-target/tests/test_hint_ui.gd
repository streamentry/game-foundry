extends SceneTree

const R = preload("res://rules.gd")
const SAVE := "user://twin_target_v1.cfg"

var failures := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", reason)


func _initialize() -> void:
	call_deferred("run")


func fresh_scene():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	return game


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

	# Hint ladder on a fresh hand.
	var game = fresh_scene()
	await process_frame
	game.index = 0
	game.target = 0
	game.reset_hand()
	game.hint()
	check("A good first step makes" in game.status.text, "first hint should name a stone, got '%s'" % game.status.text)
	check(game.hint_button.text == "Show step", "hint button should read 'Show step' after first hint, got '%s'" % game.hint_button.text)
	game.hint()
	check(game.status.text.begins_with("Try "), "second hint should name a step, got '%s'" % game.status.text)
	check(game.selected >= 0 and game.operation != "", "second hint should select the first card and operator")

	# A successful move resets the ladder.
	var h: Dictionary = R.hint_for(game.values, game.goal(), 2)
	check(str(h["kind"]) == "step", "level 2 hint should be a step")
	game.tap_card(int(h["j"]))
	check(game.hint_level == 0, "a move should reset hint_level to 0, got %d" % game.hint_level)

	# Undo resets the ladder too.
	game.hint()
	check(game.hint_level == 1, "hint after move should be level 1")
	game.undo()
	check(game.hint_level == 0, "undo should reset hint_level to 0, got %d" % game.hint_level)

	# Toggle motion persists across a fresh scene.
	game.toggle_motion()
	check(game.reduced_motion, "toggle_motion should turn reduced motion on")
	game.queue_free()
	await process_frame
	game = fresh_scene()
	await process_frame
	check(game.reduced_motion, "reduced motion should persist across a reload")
	game.queue_free()
	await process_frame

	# Old version 1 save (before the new optional keys) must still load.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var cfg := ConfigFile.new()
	cfg.set_value("state", "version", 1)
	cfg.set_value("state", "completed", {"p:1:0": true})
	cfg.set_value("state", "practice", 2)
	cfg.set_value("state", "large", true)
	check(cfg.save(SAVE) == OK, "could not write old-style save fixture")
	game = fresh_scene()
	await process_frame
	check(game.completed.has("p:1:0"), "old save should keep completed targets")
	check(game.large, "old save should keep large text")
	check(not game.reduced_motion, "old save without reduced_motion should default to false")
	check("1 of 48 targets" in game.mode_label.text, "old save should show '1 of 48 targets', got '%s'" % game.mode_label.text)

	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Twin Target hint UI failures: ", failures)
	quit(1 if failures else 0)
