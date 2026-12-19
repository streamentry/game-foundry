extends SceneTree
## "?" help sheet on the real scene: the Help button opens the sheet; the sheet
## explains the rules in three steps and every board mark (ring, disc, fixed clue,
## conflict, hint highlight, chapter pips); "Why?" says so when no hint has been used
## and shows the last hint after one; Close (or a tap on the dimmed area) hides the
## sheet and gives focus back to the Help button. The Help button stays inside a
## 375x667 phone screen, and the open sheet keeps text contrast and 16 px text.
const Store = preload("res://scripts/progress_store.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Display = preload("res://scripts/display.gd")
const NO_HINT := "Ask for a hint and its reason shows here."
const KEY_TEXTS := ["ring", "disc", "fixed clue", "conflict", "hint", "chapter"]
const STEP_TEXTS := ["Tap a square", "Each row and column", "No two finished rows"]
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
	if FileAccess.file_exists(Store.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.SAVE_PATH))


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


## Lowest font size among the visible labels inside the sheet.
func _sheet_min_px(sheet: Node) -> int:
	var smallest := 999
	for node in sheet.find_children("*", "Label", true, false):
		var label := node as Label
		if label.is_visible_in_tree() and label.text != "":
			smallest = mini(smallest, label.get_theme_font_size("font_size"))
	return smallest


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

	# Open: the sheet shows, with the steps, the key and the "Why?" line.
	help.grab_focus()
	await _settle(1)
	expect(_focus_owner() == help, "the Help button has focus before opening")
	help.pressed.emit()
	await _settle(2)
	expect(sheet.visible, "the Help button opens the sheet")

	var step_found: Array[bool] = [false, false, false]
	for node in sheet.find_children("*", "Label", true, false):
		var text := str((node as Label).text)
		for i in range(STEP_TEXTS.size()):
			step_found[i] = step_found[i] or text.begins_with(STEP_TEXTS[i])
	for i in range(STEP_TEXTS.size()):
		expect(step_found[i], "the sheet has rule step %d (%s)" % [i + 1, STEP_TEXTS[i]])

	var names: Array[String] = []
	for node in scene.get_tree().get_nodes_in_group("help_key"):
		if sheet.is_ancestor_of(node):
			names.append(str((node as Control).accessibility_name))
	expect(names.size() >= 6, "the key has at least six entries (%d)" % names.size())
	for item in names:
		expect(item != "", "every key entry has an accessible name")
	for wanted in KEY_TEXTS:
		var found := false
		for item in names:
			found = found or item.to_lower().contains(wanted)
		expect(found, "the key explains: %s" % wanted)

	var why: Label = sheet.find_child("WhyLabel", true, false)
	expect(why != null and why.text == NO_HINT, "Why? says no hint is used yet")
	expect(_sheet_min_px(sheet) >= 16, "every sheet label is at least 16 px (smallest %d)" % _sheet_min_px(sheet))
	var low := Display.contrast_failures(scene, 4.5, 3.0)
	expect(low.is_empty(), "text on the open sheet keeps 4.5:1 contrast; low: %s" % "; ".join(low))

	# Close: the sheet hides and focus goes back to the Help button.
	var close := _close_button(sheet)
	expect(close != null, "the sheet has a Close button")
	if close != null:
		close.pressed.emit()
	await _settle(2)
	expect(not sheet.visible, "Close hides the sheet")
	expect(sheet.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a closed sheet ignores the mouse again")
	expect(_focus_owner() == help, "Close returns focus to the Help button")

	# A tap on the dimmed area also closes it.
	help.pressed.emit()
	await _settle(2)
	expect(sheet.visible, "the Help button opens the sheet again")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	sheet._gui_input(tap)
	await _settle(2)
	expect(not sheet.visible and _focus_owner() == help, "a tap on the dimmed area closes the sheet and returns focus")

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

	# A new puzzle clears the sentence kept for Why?.
	scene._open_level(1)
	await _settle(4)
	expect(str(scene.last_why) == "", "a different puzzle clears the Why? sentence")
	help = _help_button(scene)  # the play view is rebuilt for a new puzzle
	expect(help != null, "the Help button is still in the header on the new puzzle")
	if help == null:
		quit(1)
		return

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
