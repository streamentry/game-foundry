extends SceneTree
## "?" help sheet on the real scene: the round Help button (44 pt or larger) opens
## the sheet; it shows the rules in three steps and a key that explains every
## mark on the board (tile, picked tile, hint outline, empty slot, adds left, used add, spare add);
## "Why?" says no hint yet, then explains the last hint; Close hides the sheet and gives focus
## back to the Help button.
const KEY_TEXTS := ["Tile:", "Picked tile", "Hint outline", "Empty slot", "Add left", "ring is an add used", "Spare add"]
const NO_HINT := "No hint used yet."
var checks := 0
var failures := 0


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
	for p in ["user://ten_pair_v1.json", "user://ten_pair_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(frames: int = 3) -> void:
	for i in frames:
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


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)
	var help := _help_button(scene)
	expect(help != null, "the header has a Help button")
	if help == null:
		quit(1)
		return
	expect(help.size.x >= 44 and help.size.y >= 44 and help.text == "?", "Help is a round ? button of at least 44 pt")
	expect(scene.sheets.help_sheet() == null, "the sheet starts closed")
	help.grab_focus()
	help.pressed.emit()
	await _settle(2)
	var sheet: Control = scene.sheets.help_sheet()
	expect(sheet != null and sheet.is_visible_in_tree(), "Help opens the sheet")
	var names: Array[String] = []
	for node in scene.get_tree().get_nodes_in_group("help_key"):
		if sheet != null and sheet.is_ancestor_of(node):
			names.append(str((node as Control).accessibility_name))
	expect(names.size() >= 6, "the key has an entry for every mark (%d)" % names.size())
	for wanted in KEY_TEXTS:
		var found := false
		for item in names:
			found = found or item.contains(wanted)
		expect(found, "the key explains: %s" % wanted)
	var why: Label = sheet.find_child("WhyLabel", true, false) if sheet != null else null
	expect(why != null and why.text == NO_HINT, "Why? says no hint is used yet")
	# The sheet fits the narrowest phone: nothing sticks out past the right edge at 375 pt.
	root.size = Vector2i(375, 667)
	await _settle(3)
	var width: float = scene.get_viewport().get_visible_rect().size.x
	var out: Array[String] = []
	for node in sheet.find_children("*", "Control", true, false):
		var c := node as Control
		if c.is_visible_in_tree() and c.size.x > 0.0 and c.get_global_rect().end.x > width + 1.0:
			out.append("%s %s ends at %d" % [c.get_class(), c.name, int(c.get_global_rect().end.x)])
	expect(out.is_empty(), "help sheet fits 375 pt wide: %s" % ", ".join(out.slice(0, 4)))
	root.size = Vector2i(414, 896)
	await _settle(3)
	var close := _close_button(sheet)
	expect(close != null, "the sheet has a Close button")
	close.pressed.emit()
	await _settle(2)
	expect(scene.sheets.help_sheet() == null, "Close hides the sheet")
	expect(scene.sheet_layer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a closed sheet lets taps through")
	expect(root.gui_get_focus_owner() == help, "Close returns focus to Help")
	# After a hint, Why? explains it.
	scene.hint()
	help.pressed.emit()
	await _settle(2)
	sheet = scene.sheets.help_sheet()
	why = sheet.find_child("WhyLabel", true, false)
	expect(why != null and why.text != NO_HINT and why.text.length() > 12, "Why? explains the last hint: %s" % (why.text if why else ""))
	_close_button(sheet).pressed.emit()
	await _settle(2)
	expect(scene.sheets.help_sheet() == null and root.gui_get_focus_owner() == help, "second close returns focus to Help")
	scene.queue_free()
	await _settle(1)
	_clean()
	print("help sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
