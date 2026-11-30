extends SceneTree
## QA hooks: qa_reset, qa_play_moves and qa_set_text_scale, and the debug autoplay, which must be
## inert unless QA_AUTOPLAY holds a positive integer in a debug build.
const Main = preload("res://scripts/main.gd")
const Progress = preload("res://scripts/progress.gd")
const AUTOPLAY_DONE: String = "user://qa_autoplay_done.txt"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Progress.remove_files()
	expect(Main.autoplay_moves("", true) == 0, "an absent QA_AUTOPLAY is inert")
	expect(Main.autoplay_moves("12", false) == 0, "autoplay never runs in a release build")
	expect(Main.autoplay_moves("0", true) == 0, "zero is inert")
	expect(Main.autoplay_moves("-3", true) == 0, "a negative count is inert")
	expect(Main.autoplay_moves("abc", true) == 0, "a non-numeric value is inert")
	expect(Main.autoplay_moves("7", true) == 7, "a positive count is honoured in a debug build")
	expect(Main.autoplay_moves("99999", true) == Main.AUTOPLAY_CAP, "autoplay is capped")
	# The scene with the variable cleared: no autoplay, no moves, no done file.
	OS.set_environment("QA_AUTOPLAY", "")
	if FileAccess.file_exists(AUTOPLAY_DONE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTOPLAY_DONE))
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await create_timer(1.0).timeout
	expect(int(app.state["moves"]) == 0, "without QA_AUTOPLAY the game waits for the player")
	expect(not FileAccess.file_exists(AUTOPLAY_DONE), "without QA_AUTOPLAY no autoplay result is written")
	# qa_reset: deterministic for a seed, keeps the best score, clears undo.
	app.best = 500
	app.qa_reset(20261129)
	var first: Array = app.state["cells"].duplicate()
	app.qa_play_moves(6)
	expect(app.undo_stack.size() == int(app.state["moves"]), "qa moves go through the normal undo history")
	app.qa_reset(20261129)
	expect(app.state["cells"] == first, "qa_reset with the same seed gives the same board")
	expect(app.undo_stack.is_empty() and int(app.state["moves"]) == 0, "qa_reset starts a clean run")
	expect(app.best >= 500, "qa_reset keeps the best score")
	# qa_play_moves: n changing moves, or fewer only when the game is over.
	app.qa_play_moves(12)
	expect(int(app.state["moves"]) == 12 or bool(app.state["over"]), "qa_play_moves makes n changing moves")
	# qa_set_text_scale: same path as the button, saved, and sizes follow.
	app.qa_set_text_scale(1.5)
	expect(app.size_button.text == "Text size 150%", "the text size button reads 150%")
	expect(app.status_label.get_theme_font_size("font_size") == 24, "labels scale to 150% (16 px -> 24 px)")
	expect(is_equal_approx(float(Progress.load_saved()["text_scale"]), 1.5), "150% text size is saved")
	app.qa_set_text_scale(1.0)
	expect(app.status_label.get_theme_font_size("font_size") == 16, "labels return to 16 px at 100%")
	app._cycle_text_size()
	expect(is_equal_approx(app.text_scale, 1.25), "the button cycles 100% to 125%")
	app._cycle_text_size()
	app._cycle_text_size()
	expect(is_equal_approx(app.text_scale, 1.0), "the button cycles back to 100%")
	app.queue_free()
	await process_frame
	Progress.remove_files()
	print("QA hooks: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
