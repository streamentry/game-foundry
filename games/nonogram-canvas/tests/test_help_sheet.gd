extends SceneTree
## "?" help sheet on the real scene: the Help button opens the sheet; the sheet
## explains every board mark; "Why?" says so when no hint has been used and shows the
## last hint after one; Close hides the sheet and gives focus back to the Help button.
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const NO_HINT := "No hint used on this board yet."
const KEY_TEXTS := ["filled square", "crossed square", "not decided", "matches", "just tapped"]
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
		push_error("help sheet watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	DailyBoard.clear_all()
	HintLog.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _help_button(scene: Node) -> Button:
	for node in scene.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and b.accessibility_name == "Help":
			return b
	return null


func _close_button(sheet: Node) -> Button:
	for node in sheet.find_children("*", "Button", true, false):
		if (node as Button).accessibility_name == "Close":
			return node as Button
	return null


func _focus_owner() -> Control:
	return root.gui_get_focus_owner()


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(6)

	var help := _help_button(scene)
	expect(help != null, "the header has a Help button")
	if help == null:
		quit(1)
		return
	var sheet: Control = scene.help_sheet()
	expect(not sheet.visible, "the sheet starts closed")
	expect(sheet.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a closed sheet ignores the mouse")

	# Open: the sheet shows, with the key and the "Why?" line.
	help.grab_focus()
	await _settle(1)
	expect(_focus_owner() == help, "the Help button has focus before opening")
	help.pressed.emit()
	await _settle(2)
	expect(sheet.visible, "the Help button opens the sheet")
	var names: Array[String] = []
	for node in scene.get_tree().get_nodes_in_group("help_key"):
		if sheet.is_ancestor_of(node):
			names.append(str((node as Control).accessibility_name))
	expect(names.size() >= 5, "the key has at least five entries (%d)" % names.size())
	for item in names:
		expect(item != "", "every key entry has an accessible name")
	for wanted in KEY_TEXTS:
		var found := false
		for item in names:
			found = found or item.contains(wanted)
		expect(found, "the key explains: %s" % wanted)
	var why: Label = sheet.find_child("WhyLabel", true, false)
	expect(why != null and why.text == NO_HINT, "Why? says no hint is used yet")

	# Close: the sheet hides and focus goes back to the Help button.
	var close := _close_button(sheet)
	expect(close != null, "the sheet has a Close button")
	if close != null:
		close.pressed.emit()
	await _settle(2)
	expect(not sheet.visible, "Close hides the sheet")
	expect(sheet.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a closed sheet ignores the mouse again")
	expect(_focus_owner() == help, "Close returns focus to the Help button")

	# After one hint, Why? shows that hint's sentence.
	scene._hint()
	help.grab_focus()
	help.pressed.emit()
	await _settle(2)
	why = sheet.find_child("WhyLabel", true, false)
	expect(why != null and why.text != "" and why.text != NO_HINT,
		"after a hint, Why? shows the sentence for it")
	expect(why != null and (why.text.contains("so they are certain") or why.text.contains("fewest open squares")), "the Why sentence explains the last hint: " + (why.text if why != null else ""))
	_close_button(sheet).pressed.emit()
	await _settle(2)
	expect(not sheet.visible and _focus_owner() == help, "the second close also returns focus to Help")

	scene.queue_free()
	await process_frame
	_clean()
	if failures == 0:
		print("PASS help sheet %d checks" % checks)
	else:
		print("help sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
