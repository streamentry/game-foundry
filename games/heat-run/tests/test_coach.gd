extends SceneTree
## First-run coach and unreadable-save notice. The three coach steps advance only
## on real moves, undo never moves them back, the step is saved, and a save that
## cannot be read starts a fresh run with a calm notice.
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Progress = preload("res://scripts/progress.gd")
const Main = preload("res://scripts/main.gd")
const RECOVERY_TEXT: String = "Your saved run could not be read, so a new run has started."
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	Progress.delete_saved()
	call_deferred("_run")


func _run() -> void:
	await _coach_run()
	await _recovery_run()
	Progress.delete_saved()
	finish()


func _coach_run() -> void:
	var app: Control = await _open_screen()
	expect(app.coach_step() == 0, "a new run starts the coach at step 0")
	expect(app.status_label.text == Main.COACH_LINES[0], "step 0 shows the first coach line")
	expect(_color_of(app.status_label) == Catalog.BRASS, "the coach line is brass")

	var first: String = _changing_direction(app.game)
	expect(first != "", "the new run has a changing move")
	expect(app.apply_direction(first), "the first swipe moves the board")
	expect(app.coach_step() == 1, "the first real move moves the coach to step 1")
	expect(app.status_label.text == Main.COACH_LINES[1], "step 1 shows the merge line")

	# Only moves that do not merge are played here, so the coach must stay at step 1.
	var scoring: String = _scoring_direction(app.game)
	var moves: int = 0
	while scoring == "" and moves < 200 and not bool(app.game["over"]):
		var dir: String = _changing_direction(app.game)
		if dir == "":
			break
		app.apply_direction(dir)
		moves += 1
		scoring = _scoring_direction(app.game)
	expect(app.coach_step() == 1, "moves without a merge keep the coach at step 1")
	expect(scoring != "", "a merge is available within 200 moves")
	expect(app.apply_direction(scoring), "the merge move is legal")
	expect(app.coach_step() == 2, "a move that raises the score moves the coach to step 2")
	expect(app.status_label.text == Main.COACH_LINES[2], "step 2 shows the heat line")

	app.undo_last()
	expect(app.coach_step() == 2, "undo does not move the coach back from step 2")
	expect(app.status_label.text == Main.COACH_LINES[2], "the heat line is still shown after undo")
	expect(app.apply_direction(_changing_direction(app.game)), "a move after undo is legal")
	expect(app.coach_step() == 3, "the next successful move completes the coach")
	expect(app.status_label.text == str(app.game["note"]), "after the coach the status shows the game note")
	expect(_color_of(app.status_label) == Catalog.INK, "the game note is ink")

	app.undo_last()
	expect(app.coach_step() == 3, "undo does not move a finished coach back")
	var saved: Dictionary = Progress.load_saved(1)
	expect(int(saved["coach_step"]) == 3, "the finished coach step is saved")
	expect(not saved.has("recovered"), "a readable save is not reported as recovered")

	app.queue_free()
	await process_frame
	Progress.delete_saved()


func _recovery_run() -> void:
	_write_raw("this is not json {{{")
	var app: Control = await _open_screen()
	expect(app.status_label.text == RECOVERY_TEXT, "an unreadable save shows the notice, got \"%s\"" % app.status_label.text)
	expect(_color_of(app.status_label) == Catalog.INK, "the notice is ink")
	expect(not app.data.has("recovered"), "the recovered flag is not kept in the run data")
	expect(app.coach_step() == 0, "a recovered run starts the coach again")
	expect(FileAccess.file_exists(Progress.UNREADABLE_PATH), "the unreadable save is kept aside")
	expect(app.apply_direction(_changing_direction(app.game)), "a move after recovery is legal")
	expect(app.status_label.text != RECOVERY_TEXT, "the next move replaces the notice")

	app.queue_free()
	await process_frame
	Progress.delete_saved()
	expect(not FileAccess.file_exists(Progress.UNREADABLE_PATH), "deleting the save removes the unreadable copy")


func _open_screen() -> Control:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	return app


func _color_of(label: Label) -> Color:
	return label.get_theme_color("font_color")


func _write_raw(text: String) -> void:
	var file: FileAccess = FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _changing_direction(state: Dictionary) -> String:
	for dir in Rules.DIRS:
		if bool(Rules.slide_board(state["cells"], str(dir))["changed"]):
			return str(dir)
	return ""


## A direction that changes the board and scores at least one merge, or "".
func _scoring_direction(state: Dictionary) -> String:
	for dir in Rules.DIRS:
		var slid: Dictionary = Rules.slide_board(state["cells"], str(dir))
		if bool(slid["changed"]) and int(slid["score"]) > 0:
			return str(dir)
	return ""


func finish() -> void:
	print("Coach: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
