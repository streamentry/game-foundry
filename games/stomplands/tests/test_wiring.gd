extends SceneTree
## Checks that the moment line, Suggest, records and blocked-move feedback are wired
## into the real scene. Prints "Wiring: N checks, M failures".
const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Records = preload("res://scripts/records.gd")
const Settings = preload("res://scripts/settings.gd")
const SETTINGS_PATH: String = "user://stomplands_settings.json"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(20.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Wiring test watchdog: the UI check did not finish")
	quit(1)


func cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", SETTINGS_PATH,
			Records.FILE_PATH, Records.FILE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func collect(node: Node, out: Array) -> void:
	out.append(node)
	for child in node.get_children():
		collect(child, out)


func one_hut_at(index: int) -> Array:
	var cells: Array = []
	cells.resize(Codes.CELLS)
	cells.fill(Codes.EMPTY)
	cells[index] = Codes.HUT
	return cells


func two_skyscrapers_at_top_left() -> Array:
	var cells: Array = []
	cells.resize(Codes.CELLS)
	cells.fill(Codes.EMPTY)
	cells[0] = Codes.SKYSCRAPER
	cells[1] = Codes.SKYSCRAPER
	return cells


func _run() -> void:
	cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "the main scene loads")
	if packed == null:
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.qa_reset(20261129)
	_check_blocked_move(app)
	_check_hatch_moment(app)
	_check_suggest(app)
	_check_suggest_button(app)
	_check_records(app)
	_check_font_sizes(app)
	await _check_reduced_motion(app)
	app.queue_free()
	await process_frame
	cleanup()
	print("Wiring: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_blocked_move(app) -> void:
	app.state = Rules.custom(one_hut_at(0))
	app.history.clear()
	app._refresh()
	var snapshot: Dictionary = app.state.duplicate(true)
	var history_before: int = app.history.size()
	app._move("left")
	expect(app.history.size() == history_before, "a blocked move adds nothing to the history")
	expect(app.state == snapshot, "a blocked move leaves the state unchanged")
	expect(app.hint_label.text.contains("Nothing can slide"), "a blocked move explains why nothing happened")


func _check_hatch_moment(app) -> void:
	app.state = Rules.custom(two_skyscrapers_at_top_left())
	app.history.clear()
	app._refresh()
	app._move("left")
	expect(app.moment_label.text.contains("hatched"), "a hatch shows the moment line (got '%s')" % app.moment_label.text)
	expect(app.board.highlight_giant, "a hatch highlights the Giant on the board")
	app._undo()
	expect(app.moment_label.text == "", "Undo clears the moment line")
	expect(not app.board.highlight_giant, "Undo clears the board highlight")


func _check_suggest(app) -> void:
	app.qa_reset(5)
	var snapshot: Dictionary = app.state.duplicate(true)
	var history_before: int = app.history.size()
	app._suggest()
	expect(app.state == snapshot, "Suggest never changes the state")
	expect(app.history.size() == history_before, "Suggest never changes the history")
	expect(app.hint_label.text.begins_with("Try "), "Suggest names a swipe (got '%s')" % app.hint_label.text)
	var focused: bool = false
	for button: Button in app.arrows:
		if button.has_focus():
			focused = true
	expect(focused, "Suggest moves focus to the suggested arrow button")


func _check_suggest_button(app) -> void:
	var button: Button = app.suggest_button
	expect(button != null, "the Suggest button exists")
	if button == null:
		return
	expect(button.custom_minimum_size.y >= 48.0, "the Suggest button is at least 48 px tall")
	expect(button.get_theme_font_size("font_size") >= 16, "the Suggest button text is at least 16 px")
	expect(button.accessibility_name == "Suggest a move", "the Suggest button has the spoken name 'Suggest a move'")


func _check_records(app) -> void:
	expect(app.records_label.text.begins_with("City records"), "the game-over panel shows city records")
	expect(app.help_records_label.text.begins_with("City records"), "the How to play panel shows city records")


func _check_font_sizes(app) -> void:
	var nodes: Array = []
	collect(app, nodes)
	var small: int = 0
	for node in nodes:
		if node is Label or node is Button:
			if int(node.get_theme_font_size("font_size")) < 16:
				small += 1
	expect(small == 0, "every label and button uses text of at least 16 px (wiring)")


func _check_reduced_motion(app) -> void:
	# Let any nudge from the earlier blocked move finish first.
	await create_timer(0.4).timeout
	app.reduce_motion = true
	app.state = Rules.custom(one_hut_at(0))
	app._refresh()
	app._move("left")
	expect(not app.board.is_animating(), "a blocked move with Reduce motion does not animate the board")
	app.reduce_motion = false
