extends SceneTree
## First-board coach (Star Atlas): advance() is pure, the saved step round-trips and
## survives a corrupt file, and the real scene shows step 0 on board 1, moves on with
## real taps (star, then dot), and stays hidden once the coach is finished.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Coach = preload("res://scripts/coach.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("coach test watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	Coach.clear()
	DailyBoard.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _write(text: String) -> void:
	var file := FileAccess.open(Coach.PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _check_pure() -> void:
	expect(Coach.advance(0, 0, 1, false) == 1, "step 0 + star -> 1")
	expect(Coach.advance(0, 0, 2, false) == 0, "step 0 + dot -> 0")
	expect(Coach.advance(1, 1, 2, false) == 2, "step 1 + star turned to dot -> 2")
	expect(Coach.advance(1, 0, 1, false) == 1, "step 1 + empty->star -> 1")
	expect(Coach.advance(2, 0, 1, false) == 2, "step 2 + not solved -> 2")
	expect(Coach.advance(0, 0, 1, true) == Coach.DONE, "step 0 + solved -> done")
	expect(Coach.advance(1, 1, 2, true) == Coach.DONE, "step 1 + solved -> done")
	expect(Coach.advance(2, 1, 1, true) == Coach.DONE, "step 2 + solved -> done")
	expect(Coach.advance(Coach.DONE, 0, 1, false) == Coach.DONE, "done stays done")
	expect(Coach.step_text(0) != "" and Coach.step_text(1) != "" and Coach.step_text(2) != "", "steps 0-2 have text")
	expect(Coach.step_text(Coach.DONE) == "", "done has no text")


func _check_persistence() -> void:
	Coach.clear()
	expect(Coach.load_step() == 0, "missing file -> step 0")
	Coach.save_step(2)
	expect(Coach.load_step() == 2, "saved step 2 loads back")
	Coach.save_step(Coach.DONE)
	expect(Coach.load_step() == Coach.DONE, "saved done loads back")
	_write("{not json")
	expect(Coach.load_step() == 0, "corrupt file -> step 0")
	_write("[1, 2]")
	expect(Coach.load_step() == 0, "wrong type -> step 0")
	_write("{\"step\": \"two\"}")
	expect(Coach.load_step() == 0, "wrong value type -> step 0")
	_write("{\"step\": 99}")
	expect(Coach.load_step() == Coach.DONE, "out of range is clamped to done")
	Coach.clear()
	expect(not FileAccess.file_exists(Coach.PATH), "clear removes the coach file")


func _check_scene() -> void:
	_clean()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	expect(app.coach_label.visible, "coach shows on fresh board 1")
	expect(app.coach_label.text == Coach.step_text(0), "coach starts at step 0 text")
	var first: int = int(Factory.reference_stars(0)[0])
	app._tap(first)
	expect(app.coach_step == 1, "real star tap advances coach to step 1")
	expect(app.coach_label.text == Coach.step_text(1), "coach shows step 1 text")
	app._tap(first)
	expect(app.coach_step == 2, "turning the star into a dot advances coach to step 2")
	expect(app.coach_label.text == Coach.step_text(2), "coach shows step 2 text")
	expect(Coach.load_step() == 2, "coach step is saved")
	app.queue_free()
	await process_frame

	Coach.save_step(Coach.DONE)
	var again = packed.instantiate()
	root.add_child(again)
	await process_frame
	await process_frame
	expect(again.coach_step == Coach.DONE, "finished coach loads on a fresh scene")
	expect(not again.coach_label.visible, "finished coach stays hidden")
	again.queue_free()
	await process_frame


func _run() -> void:
	_check_pure()
	_check_persistence()
	await _check_scene()
	_clean()
	print("COACH: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
