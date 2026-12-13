extends SceneTree
## Help sheet (play-first rule: a "?" on every play screen). Checks that:
##   1. "?" is at least 44 px, named "Help", and a press opens the sheet;
##   2. the sheet explains every mark the board shows and the Hint rule;
##   3. Close hides it and gives focus back to "?";
##   4. Why? explains the last hint for the same board, asks for a new hint after a move,
##      and asks for Hint first when no hint has been given;
##   5. Escape closes the sheet.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const MIN_TOUCH := 44.0
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(18.0)
	watchdog.timeout.connect(func() -> void:
		push_error("Help sheet test watchdog: UI did not finish")
		quit(1))
	call_deferred("_run")


func _labels(node: Node, out: Array) -> Array:
	if node is Label:
		out.append(str(node.text))
	for child in node.get_children():
		_labels(child, out)
	return out


func _mentions(texts: Array, needle: String) -> bool:
	for text in texts:
		if str(text).contains(needle):
			return true
	return false


func _clear_saves() -> void:
	DailyBoard.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
	_clear_saves()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "project scene loads")
	if packed == null:
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame

	var minimum: Vector2 = app.help_button.get_combined_minimum_size()
	expect(minimum.x >= MIN_TOUCH and minimum.y >= MIN_TOUCH, "? button is at least 44 px")
	expect(app.help_button.accessibility_name == "Help", "? button is named Help")
	expect(not app.help_sheet.visible, "help sheet starts closed")

	app.help_button.pressed.emit()
	await process_frame
	expect(app.help_sheet.visible, "pressing ? opens the help sheet")
	var texts: Array = _labels(app.help_sheet, [])
	for needle in ["Each column", "Undo steps back", "Filled row", "Gold diagonal", "Gold ring", "Shaking card", "Press it again"]:
		expect(_mentions(texts, needle), "help sheet explains: " + needle)
	expect(_mentions(texts, "Arrange"), "help sheet names this board's rule line")

	app.why_button.pressed.emit()
	expect(app.why_label.text.contains("Press Hint first"), "Why? before any hint asks for Hint first")

	app._close_help()
	await process_frame
	expect(not app.help_sheet.visible, "Close hides the help sheet")
	expect(app.get_viewport().gui_get_focus_owner() == app.help_button, "focus returns to ? after Close")

	app._open_help()
	app._hint()
	app.why_button.pressed.emit()
	expect(app.why_label.text == app.hint_text and app.hint_text != "", "Why? shows the last hint's reason")
	expect(app.why_label.text.contains("Row 1"), "Why? names the row the hint is about")
	app._close_help()

	app._choose(int(Factory.reference_solution(0)[0]))
	app._open_help()
	app.why_button.pressed.emit()
	expect(app.why_label.text.contains("new explanation"), "Why? asks for a new hint after the board changes")
	app._close_help()

	app._open_help()
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	app._unhandled_input(escape)
	expect(not app.help_sheet.visible, "Escape closes the help sheet")

	app.queue_free()
	await process_frame
	_clear_saves()
	print("Help sheet: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
