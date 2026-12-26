extends SceneTree
## One check for each finding of the independent review of 2026-12-27, before 1.1.0 was sent.
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Progress = preload("res://scripts/progress.gd")
const Factory = preload("res://scripts/level_factory.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(50.0).timeout.connect(func() -> void:
		push_error("FAIL: regressions watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	for kit in ["daily", "milestones", "hint_log", "best_climbs"]:
		load("res://scripts/%s.gd" % kit).clear_all()


func _run() -> void:
	for check: Callable in [_double_tap, _parked, _past_midnight, _rtl, _language, _copied, _hint_count]:
		_clean()
		root.size = Vector2i(375, 667)
		var app: Control = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		for i in 4:
			await process_frame
		app._set_reduced_motion(true, false)
		app.coach_done = true
		await check.call(app)
		app.queue_free()
		await process_frame
	_clean()
	print("regressions checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _solve(app: Control) -> void:
	for word in app.level["route"].slice(app.state["path"].size()):
		app.qa_climb(word)


func _double_tap(app: Control) -> void:
	_solve(app)
	app.again_button.pressed.emit()
	app.onward_button.pressed.emit()
	expect(app.solved_box.visible and int(app.state["level"]) == 0, "a second tap right after the win presses nothing")
	await create_timer(0.7).timeout
	app.onward_button.pressed.emit()
	expect(int(app.state["level"]) == 1, "a moment later the way on works")


func _parked(app: Control) -> void:
	app.state["unlocked"] = 30
	app._on_map_choice(20)
	app.qa_climb(app.level["route"][0])
	app._on_map_choice(5)
	expect(app.state["path"].is_empty(), "another ladder starts at its foot")
	app._save()
	app.state = Progress.load_saved()
	app._on_map_choice(20)
	expect(app.state["path"] == [app.level["route"][0]] and not app.undo_button.disabled, "the half climbed ladder is still half climbed, also after closing the game")
	app._enter_daily()
	app._leave_daily()
	expect(app.state["path"].size() == 1, "today's board leaves it alone")
	for bad: Variant in [{"level": 25, "path": ["XXXX"]}, {"level": 29.5, "path": []}, {"level": 900, "path": ["LINE"]}, "x", null]:
		var read: Dictionary = Progress.validated({"version": 2, "level": 0, "unlocked": 30, "path": [], "parked": bad})
		expect(read["parked"] == {}, "a damaged parked climb is dropped: %s" % str(bad))


func _past_midnight(app: Control) -> void:
	app._enter_daily()
	app.daily_date = "2020-01-01"   # the day it was opened; the clock has moved on
	_solve(app)
	expect(not Daily.is_solved(Daily.today()), "yesterday's board does not count as today's")
	expect(Daily.is_solved("2020-01-01"), "it counts for the day it was opened")


func _rtl(app: Control) -> void:
	app.choose_language("ar")
	app.sheets.close()
	for label: Label in [app.status_label, app.solve_label, app.sheets.why_label]:
		expect(label.text_direction == Control.TEXT_DIRECTION_INHERITED and label.is_layout_rtl(), "Arabic lines run right to left also when they begin with an English word")
	expect(app.route_label.text_direction == Control.TEXT_DIRECTION_LTR, "the climbed words run left to right")
	app.choose_language("en")


func _language(app: Control) -> void:
	app.hint()
	var links := root.size_changed.get_connections().size()
	app.choose_language("de")
	expect(root.size_changed.get_connections().size() == links, "pages of the old language let go of the window (%d, before %d)" % [root.size_changed.get_connections().size(), links])
	app._open_help()
	expect(not app.sheets.why_label.text.contains("Fewest"), "Why? follows the language (%s)" % app.sheets.why_label.text)
	app.sheets.close()
	app.choose_language("en")


func _copied(app: Control) -> void:
	_solve(app)
	app._share()
	expect(app.solve_label.is_visible_in_tree() and app.solve_label.text.begins_with("Copied"), "Copy challenge answers on the win screen too")


func _hint_count(app: Control) -> void:
	app.hint()
	app.hint()
	expect(HintLog.used("w0") == 1, "a second press counts")
	app.climb()
	_solve(app)
	expect(app.solve_label.text.contains("Solved with 1 hint."), "the win names the hint (%s)" % app.solve_label.text)
	app.restart()
	_solve(app)
	expect(not app.solve_label.text.contains("hint"), "a climb without hints says nothing of an earlier one")
