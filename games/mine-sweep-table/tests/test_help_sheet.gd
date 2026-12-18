extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## "?" help sheet on the real scene: the round Help button (44 pt or larger) opens the sheet; it
## shows the rules in three steps and a key that explains every mark on the board and toolbar;
## "Why?" says no hint yet, then explains the last hint; Close hides the sheet and gives focus
## back to the Help button.
const KEY_TEXTS := ["Hidden square", "Flag: marks", "Number: mines", "Mine counter", "Reveal and Flag", "Hint button",
	"Undo button", "Lit square", "Outlined number", "Mine: shown", "Crossed flag"]
const NO_HINT := "No hint used yet."
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("help sheet watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://mine_sweep_v1.json", "user://mine_sweep_v1.json.tmp"]:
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
	expect(names.size() >= 10, "the key has an entry for every mark (%d)" % names.size())
	for wanted in KEY_TEXTS:
		var found := false
		for item in names:
			found = found or item.contains(wanted)
		expect(found, "the key explains: %s" % wanted)
	var why: Label = sheet.find_child("WhyLabel", true, false) if sheet != null else null
	expect(why != null and why.text == NO_HINT, "Why? says no hint is used yet")
	var close := _close_button(sheet)
	expect(close != null, "the sheet has a Close button")
	close.pressed.emit()
	await _settle(2)
	expect(scene.sheets.help_sheet() == null, "Close hides the sheet")
	expect(scene.sheet_layer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a closed sheet lets taps through")
	expect(root.gui_get_focus_owner() == help, "Close returns focus to Help")
	# After a hint, Why? explains it.
	scene.qa_play_moves(1)
	scene.hint()
	help.pressed.emit()
	await _settle(2)
	sheet = scene.sheets.help_sheet()
	why = sheet.find_child("WhyLabel", true, false)
	expect(why != null and why.text != NO_HINT and why.text.length() > 12, "Why? explains the last hint: %s" % (why.text if why else ""))
	_close_button(sheet).pressed.emit()
	await _settle(2)
	expect(scene.sheets.help_sheet() == null and root.gui_get_focus_owner() == help, "second close returns focus to Help")
	# The sheet fits narrow phones too.
	root.size = Vector2i(375, 667)
	await _settle(3)
	help.pressed.emit()
	await _settle(2)
	sheet = scene.sheets.help_sheet()
	var width: float = scene.get_viewport().get_visible_rect().size.x
	var out := 0
	for c in sheet.find_children("*", "Control", true, false):
		if (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().end.x > width + 1.0:
			out += 1
	expect(out == 0, "nothing in the help sheet passes the right edge at 375 wide (%d)" % out)
	scene.queue_free()
	await _settle(1)
	_clean()
	print("help sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
