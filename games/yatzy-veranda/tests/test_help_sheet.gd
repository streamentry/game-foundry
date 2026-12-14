extends SceneTree
## The "?" help sheet on the real scene: one visible, touch-sized Help button inside the
## screen; it opens a sheet with the rules in three steps, a key for every mark the card
## and tray show, and a "Why?" line for the underlined box; Close and a tap outside both
## close it and return focus to Help; pass and play opens it too.
const HelpSheet = preload("res://scripts/help_sheet.gd")
const MIN_PT := 44.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("help sheet watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _help_buttons(scene: Node) -> Array:
	var out: Array = []
	for node in scene.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and b.accessibility_name == "Help":
			out.append(b)
	return out


func _sheet_texts(scene: Node) -> Array:
	var out: Array = []
	for node in scene.sheet_layer.find_children("*", "Control", true, false):
		var c := node as Control
		if c is Label:
			out.append(str((c as Label).text))
		if c.accessibility_name != "":
			out.append(str(c.accessibility_name))
	return out


func _sheet_open(scene: Node) -> bool:
	return scene.sheet_layer.get_child_count() > 0


func _why_text(scene: Node) -> String:
	var why: Label = scene.sheet_layer.find_child("WhyLabel", true, false)
	return why.text if why != null else ""


func _check_button(scene: Node, size: Vector2i, label: String) -> void:
	root.size = size
	await _settle(4)
	var helps := _help_buttons(scene)
	expect(helps.size() == 1, "%s: exactly one visible Help button (found %d)" % [label, helps.size()])
	if helps.size() != 1:
		return
	var b := helps[0] as Button
	expect(b.size.x >= MIN_PT and b.size.y >= MIN_PT, "%s: Help is at least 44 x 44 (%dx%d)" % [label, int(b.size.x), int(b.size.y)])
	var view := scene.get_viewport().get_visible_rect()
	var rect := b.get_global_rect()
	expect(rect.position.x >= 0.0 and rect.end.x <= view.size.x and rect.end.y <= view.size.y, "%s: Help is inside the screen" % label)
	var menu: Button = null
	for node in scene.find_children("*", "Button", true, false):
		if (node as Button).text == "Menu" and (node as Button).is_visible_in_tree():
			menu = node
	if menu != null:
		expect(menu.get_global_rect().end.x <= view.size.x, "%s: Menu stays inside the screen beside Help" % label)
	var title: Label = scene.title_label
	expect(title.get_global_rect().end.x <= rect.position.x + 1.0, "%s: the title ends before the Help button" % label)


func _close_checks(scene: Node, help: Button, how: String) -> void:
	await _settle(2)
	expect(not _sheet_open(scene), "%s closes the sheet" % how)
	expect(root.gui_get_focus_owner() == help, "%s returns focus to Help" % how)


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	scene.qa_reset(1)
	await _settle(2)
	await _check_button(scene, Vector2i(414, 896), "414x896")
	await _check_button(scene, Vector2i(375, 667), "375x667")
	var helps := _help_buttons(scene)
	if helps.size() != 1:
		quit(1)
		return
	var help: Button = helps[0]

	# Opening: rules, key and Why?.
	help.grab_focus()
	help.pressed.emit()
	await _settle(3)
	expect(_sheet_open(scene), "Help opens the sheet")
	var texts := _sheet_texts(scene)
	expect(texts.has("How to play"), "the sheet has the How to play heading")
	for line in HelpSheet.STEPS:
		expect(texts.has(line), "the sheet has the step: %s" % line)
	for key in HelpSheet.KEYS:
		expect(texts.has(String(key[2])), "the key explains: %s" % key[2])
		expect(texts.has(String(key[1])), "the key icon has an accessible name: %s" % key[1])
	expect(_why_text(scene) == HelpSheet.NO_WHY, "before a roll, Why? says how the underline works")
	var close := scene.sheet_layer.find_child("HelpClose", true, false) as Button
	expect(close != null, "the sheet has a Close button")
	if close != null:
		close.pressed.emit()
	await _close_checks(scene, help, "Close")

	# After a roll, Why? names the underlined box and its points.
	scene.roll()
	await _settle(3)
	help.grab_focus()
	help.pressed.emit()
	await _settle(3)
	var why := _why_text(scene)
	expect(why == scene.why_text() and why != HelpSheet.NO_WHY, "after a roll, Why? is the box sentence: %s" % why)
	expect(why.contains("underlined"), "the Why? sentence mentions the underline")
	var dim: Control = null
	for child in scene.sheet_layer.get_children():
		if child is ColorRect:
			dim = child
	expect(dim != null, "the sheet has a dimmed backdrop")
	if dim != null:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = true
		scene.sheets._on_dim_input(tap)
	await _close_checks(scene, help, "A tap outside")

	# Pass and play opens the same sheet.
	scene.start_game(2, 0)
	await _settle(3)
	help.grab_focus()
	help.pressed.emit()
	await _settle(3)
	expect(_sheet_open(scene), "pass and play opens the help sheet")
	scene.sheets.close_all()
	await _settle(2)

	scene.queue_free()
	await _settle(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
	print("PASS help sheet %d checks" % checks if failures == 0 else "help sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
