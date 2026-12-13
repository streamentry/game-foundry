extends SceneTree
## "?" help sheet on the real scene: the Help button opens the sheet; the sheet
## explains every board mark; "Why?" says so when no hint has been used and shows the
## last hint after one; Close hides the sheet and gives focus back to the Help button.
## The Help button also stays inside a 375x667 phone screen.
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const NO_HINT := "No hint used on this board yet."
const KEY_TEXTS := ["clue tile", "conflict mark", "selected square", "finished run"]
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
	expect(help.custom_minimum_size.x >= 44.0 and help.custom_minimum_size.y >= 44.0,
		"the Help button is at least 44 px square")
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
	expect(names.size() >= 4, "the key has at least four entries (%d)" % names.size())
	for item in names:
		expect(item != "", "every key entry has an accessible name")
	for wanted in KEY_TEXTS:
		var found := false
		for item in names:
			found = found or item.to_lower().contains(wanted)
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
	var sentence: String = str(scene.last_why)
	expect(sentence != "", "a hint sets the sentence kept for Why?")
	expect(why != null and why.text != "" and why.text != NO_HINT,
		"after a hint, Why? shows the sentence for it")
	expect(why != null and why.text == sentence, "Why? matches the last hint's sentence")
	_close_button(sheet).pressed.emit()
	await _settle(2)
	expect(not sheet.visible and _focus_owner() == help, "the second close also returns focus to Help")

	# A narrow phone: the Help button stays fully on screen.
	# The canvas uses stretch "expand", so the layout viewport is the visible rect, not the window size.
	root.size = Vector2i(375, 667)
	await _settle(6)
	var viewport: Rect2 = scene.get_viewport().get_visible_rect()
	var rect := help.get_global_rect()
	expect(viewport.encloses(rect), "the Help button lies inside a 375x667 window's viewport %s (button %s)" % [str(viewport), str(rect)])

	scene.queue_free()
	await process_frame
	_clean()
	if failures == 0:
		print("PASS help sheet %d checks" % checks)
	else:
		print("help sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
