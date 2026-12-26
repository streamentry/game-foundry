extends SceneTree
## The "?" button, the key for every board mark, "Why?" and focus return; and the text
## budget of the play screen with sheets closed.
const KEY_TEXTS := ["Pearl, two crossed", "Other shapes", "Bright ring", "Thread with numbers", "Coloured ring", "Bold pearl hem", "Tape measure", "Looking back"]
const STATUS_MAX := 10
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("help sheet watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _budget(s: Node, where: String) -> void:
	var extra: Array = []
	for node in s.find_children("*", "Label", true, false):
		var l := node as Label
		if not l.is_visible_in_tree() or l.text == "" or l in [s.status, s.title_sub] or l.text.is_valid_int():
			continue
		if not l.text in ["Hopstitch", "You", "Otto", "Vera", "Tilly", "Hugo", "Ines"]:
			extra.append(l.text)
	expect(extra.is_empty(), "%s: no instruction text on the play screen: %s" % [where, extra])
	var words: int = s.status.text.split(" ", false).size()
	expect(words <= STATUS_MAX, "%s: status within %d words (%d: %s)" % [where, STATUS_MAX, words, s.status.text])


func _run() -> void:
	root.size = Vector2i(414, 896)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await _settle(5)
	_budget(s, "first star")
	var help: Button = s.help_btn
	expect(help.size.x >= 44 and help.size.y >= 44 and help.text == "?" and help.accessibility_name == "Help", "a ? button of at least 44 pt named Help")
	help.pressed.emit()
	await _settle()
	var sheet: Control = s.sheets.help_sheet()
	expect(sheet != null and sheet.is_visible_in_tree(), "Help opens the sheet")
	var names: Array = get_nodes_in_group("help_key").filter(func(k: Node) -> bool: return sheet.is_ancestor_of(k)).map(func(k: Node) -> String: return k.accessibility_name)
	for want in KEY_TEXTS:
		expect(names.any(func(t: String) -> bool: return t.contains(want)), "the key explains: %s" % want)
	expect((sheet.find_child("WhyLabel", true, false) as Label).text == "No hint used yet.", "Why? starts empty")
	(sheet.find_child("CloseButton", true, false) as Button).pressed.emit()
	await _settle()
	expect(s.sheets.help_sheet() == null and root.gui_get_focus_owner() == help, "Close returns focus to Help")
	s.hint()
	help.pressed.emit()
	await _settle()
	expect((s.sheets.help_sheet().find_child("WhyLabel", true, false) as Label).text == s.why_text, "Why? explains the last hint")
	s.sheets.close_and_return()
	for mode in ["mid", "pick", "aim", "hint", "trail", "six", "four", "win"]:
		s.qa_mode(mode)
		await _settle(2)
		s.sheets.close_sheets()
		_budget(s, mode)
	s.queue_free()
	await _settle(1)
	print("help sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
