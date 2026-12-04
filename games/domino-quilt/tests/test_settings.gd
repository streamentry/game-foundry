extends SceneTree
## Save migration: an old save with its own Larger text switch (large = true) and no
## shared display settings file turns on the shared Larger text once. Old saves load
## without errors, and later loads do not migrate again.
const Display = preload("res://scripts/display.gd")
const SAVE = "user://domino_quilt_v1.cfg"
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	clean_files()
	await old_save_migrates()
	await second_load_keeps_choice()
	clean_files()
	print("settings checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func clean_files() -> void:
	for path in [SAVE, SAVE + ".tmp", Display.PATH, "user://feedback.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Display.clear_saved()


func write_old_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("state", "version", 1)
	cfg.set_value("state", "boards", {})
	cfg.set_value("state", "practice", 0)
	cfg.set_value("state", "large", true)
	cfg.set_value("state", "finished", {})
	check(cfg.save(SAVE) == OK, "old save written")


func load_game() -> Node:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	return game


func old_save_migrates() -> void:
	write_old_save()
	var game := load_game()
	await process_frame
	await process_frame
	check(Display.large_text, "old large=true save turns on shared Larger text")
	check(FileAccess.file_exists(Display.PATH), "migration writes the display settings file")
	check(not game.p.is_empty(), "old save still loads a board")
	game.queue_free()
	await process_frame


func second_load_keeps_choice() -> void:
	# The shared file now exists, so the old key must not override a later choice.
	Display.set_large_text(false)
	write_old_save()
	var game := load_game()
	await process_frame
	await process_frame
	check(not Display.large_text, "later load keeps the Larger text choice the player made")
	game.queue_free()
	await process_frame


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", note)
