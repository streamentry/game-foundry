extends SceneTree
## Motion on the real scene. Reduced motion: no tween runs on the tiles or the current row after a select or
## a climb, and the wheel is at rest at once. Normal motion: a selected tile pulses, a climb slides the row,
## and everything is back at rest within 0.8 s.
const Factory = preload("res://scripts/level_factory.gd")
const Motion = preload("res://scripts/motion.gd")
const LetterWheel = preload("res://scripts/letter_wheel.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var watchdog := create_timer(55.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: motion watchdog, the test did not finish")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()


func _tiles_running(app) -> int:
	var n := 0
	for tile in app.ladder.tiles:
		n += Motion.running(tile)
	return n


func _tiles_at_rest(app) -> bool:
	for tile in app.ladder.tiles:
		if tile.offset_transform_scale != Vector2.ONE or tile.offset_transform_position != Vector2.ZERO:
			return false
	return true


func _run() -> void:
	_clean()
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await create_timer(0.6).timeout   # the opening stagger of the first ladder finishes first
	var row = app.ladder.current_row
	var route: Array = Factory.reference_solution(0)

	# Reduced motion on: a select, a turn and a climb all settle at once.
	app._set_reduced_motion(true, false)
	app.select(0)
	await process_frame
	expect(_tiles_running(app) == 0, "reduced motion: no tile tween runs after a select")
	expect(_tiles_at_rest(app), "reduced motion: the tiles stay at rest after a select")
	app.wheel.choose(LetterWheel.LETTERS.find("W"))
	expect(app.wheel.letter() == "W", "reduced motion: the wheel shows the new letter at once")
	expect(app.wheel._tween == null or not app.wheel._tween.is_running(), "reduced motion: the wheel is at rest at once")
	expect(absf(fposmod(app.wheel._turn, 26.0) - LetterWheel.LETTERS.find("W")) < 0.001, "reduced motion: the wheel is turned to W")
	app.undo()
	app.qa_try(route[0])
	app.climb()
	await process_frame
	expect(app.state["path"] == [route[0]], "reduced motion: the climb is made")
	expect(_tiles_running(app) == 0 and Motion.running(row) == 0, "reduced motion: no tween runs after a climb")
	expect(row.offset_transform_position == Vector2.ZERO, "reduced motion: the current row does not slide")

	# Normal motion: a pulse on select, back at rest within 0.8 s.
	app._set_reduced_motion(false, false)
	app.select(1)
	await process_frame
	expect(Motion.running(app.ladder.tiles[1]) > 0, "normal motion: the selected tile pulses")
	app.wheel.choose(LetterWheel.LETTERS.find("H"))
	await process_frame
	expect(app.wheel._tween != null and app.wheel._tween.is_running(), "normal motion: the wheel turns")
	await create_timer(0.8).timeout
	expect(_tiles_running(app) == 0 and _tiles_at_rest(app), "normal motion: the tiles are back at rest within 0.8 s")
	expect(app.wheel._tween == null or not app.wheel._tween.is_running(), "normal motion: the wheel stops within 0.8 s")
	app.undo_button.pressed.emit()
	app.undo_button.pressed.emit()
	await create_timer(0.8).timeout

	# Normal motion on a climb: the row slides up from below and comes to rest.
	app.qa_try(route[0])
	app.climb()
	expect(row.offset_transform_position != Vector2.ZERO, "normal motion: the climbed row starts below its place")
	await create_timer(0.8).timeout
	expect(row.offset_transform_position == Vector2.ZERO, "normal motion: the current row is back at rest within 0.8 s")
	expect(_tiles_at_rest(app), "normal motion: the tiles are at rest after a climb")

	app.queue_free()
	await process_frame
	_clean()
	print("motion checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
