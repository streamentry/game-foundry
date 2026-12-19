extends SceneTree
## "?" help sheet on the real scene: the round Help button (44 px or larger) opens the
## HelpSheet with three illustrated steps, a key covering every board mark, and "Why?";
## Why? says no hint is used yet, then explains the last hint. Close hides the sheet and
## returns focus to the Help button.
const SAVE := "user://playtest_v1.json"
const MAIN := "res://scenes/main.tscn"
const STEP_TEXTS := [
	"Drag a piece onto the shape.",
	"Tap a piece to turn it. Turn back and Flip appear when you need them.",
	"Fill the shape with all seven pieces. Any arrangement that fits counts.",
]
const KEY_WORDS := ["outline", "ring", "Guide", "ink"]
const NO_HINT := "No hint used yet."
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
		print("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("help sheet watchdog")
		quit(1))
	call_deferred("run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _help_button(scene: Node) -> Button:
	for node in scene.find_children("*", "Button", true, false):
		var b := node as Button
		if b.accessibility_name == "Help":
			return b
	return null


func _close_button(sheet: Node) -> Button:
	for node in sheet.find_children("*", "Button", true, false):
		if (node as Button).text == "Close":
			return node as Button
	return null


func _texts(sheet: Node) -> Array[String]:
	var out: Array[String] = []
	for node in sheet.find_children("*", "Label", true, false):
		out.append((node as Label).text)
	return out


func run() -> void:
	_clean()
	var scene = load(MAIN).instantiate()
	root.add_child(scene)
	await _settle(4)
	scene.set_reduced_motion(true)
	await _settle(2)
	scene.goto_figure(2)
	await _settle(2)

	var help := _help_button(scene)
	expect(help != null, "the header has a Help button")
	if help == null:
		print("help sheet checks=%d failures=%d" % [checks, failures])
		quit(1)
		return
	expect(help.size.x >= 44 and help.size.y >= 44, "Help is at least 44 x 44 px (%s)" % str(help.size))
	expect(help.tooltip_text == "Help", "Help has the tooltip Help")
	expect(scene.sheets.help_sheet() == null, "the sheet starts closed")

	help.grab_focus()
	help.pressed.emit()
	await _settle(2)
	var sheet: Control = scene.sheets.help_sheet()
	expect(sheet != null and sheet.name == "HelpSheet" and sheet.is_visible_in_tree(), "Help opens the HelpSheet")
	if sheet == null:
		print("help sheet checks=%d failures=%d" % [checks, failures])
		quit(1)
		return
	var texts := _texts(sheet)
	for line in STEP_TEXTS:
		expect(texts.has(line), "the help sheet has the step: %s" % line)

	var keys: Array[Control] = []
	for node in scene.get_tree().get_nodes_in_group("help_key"):
		if sheet.is_ancestor_of(node):
			keys.append(node as Control)
	expect(keys.size() >= 5, "the key has at least five rows (%d)" % keys.size())
	for word in KEY_WORDS:
		var found := false
		for row in keys:
			for n in row.find_children("*", "Label", true, false):
				found = found or (n as Label).text.contains(word)
		expect(found, "a key row mentions: %s" % word)

	var why: Label = null
	for node in scene.get_tree().get_nodes_in_group("help_why"):
		if sheet.is_ancestor_of(node):
			why = node as Label
	expect(why != null and why.text == NO_HINT, "Why? says no hint is used yet")

	_close_button(sheet).pressed.emit()
	await _settle(2)
	expect(scene.sheets.help_sheet() == null or not scene.sheets.help_sheet().is_visible_in_tree(), "Close hides the sheet")
	expect(root.gui_get_focus_owner() == help, "Close returns focus to Help")

	scene.show_hint()
	help.pressed.emit()
	await _settle(2)
	sheet = scene.sheets.help_sheet()
	why = null
	for node in scene.get_tree().get_nodes_in_group("help_why"):
		if sheet != null and sheet.is_ancestor_of(node):
			why = node as Label
	expect(why != null and why.text.contains("outline shows where the"), "Why? explains the last hint: %s" % (why.text if why else ""))
	_close_button(sheet).pressed.emit()
	await _settle(2)
	expect(root.gui_get_focus_owner() == help, "a second close returns focus to Help")

	scene.queue_free()
	await _settle(2)
	_clean()
	print("HELP_SHEET checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
