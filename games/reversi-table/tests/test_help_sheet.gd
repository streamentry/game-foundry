extends SceneTree
## The "?" help sheet on the real scene: the Help button is one visible, touch-sized control inside
## the screen; it opens a sheet with the rules, one key row per board mark and the "Why?" line;
## Close and a tap outside both close it and return focus to Help; the Why? line shows the last
## hint's sentence; two-player mode opens it too.
const Save = preload("res://scripts/save.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const DiscView = preload("res://scripts/disc.gd")
const MAIN := "res://scenes/main.tscn"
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


func _spawn() -> Node:
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	return scene


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _free(scene: Node) -> void:
	scene.queue_free()
	await _settle(2)


## Every visible Button named "Help" in the scene.
func _help_buttons(scene: Node) -> Array:
	var out: Array = []
	for node in scene.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and b.accessibility_name == "Help":
			out.append(b)
	return out


## Every label text and accessible name the sheet layer shows.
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


func _focus_owner() -> Control:
	return root.gui_get_focus_owner()


func _why_text(scene: Node) -> String:
	var why: Label = scene.sheet_layer.find_child("WhyLabel", true, false)
	return why.text if why != null else ""


func _check_help_button(scene: Node, size: Vector2i, label: String) -> void:
	root.size = size
	await _settle(4)
	var helps := _help_buttons(scene)
	expect(helps.size() == 1, "%s: exactly one visible Help button (found %d)" % [label, helps.size()])
	if helps.size() != 1:
		return
	var b := helps[0] as Button
	expect(b.size.x >= MIN_PT and b.size.y >= MIN_PT, "%s: the Help button is at least 44 x 44 pt (%dx%d)" % [label, int(b.size.x), int(b.size.y)])
	var view := scene.get_viewport().get_visible_rect()
	var rect := b.get_global_rect()
	expect(rect.position.x >= 0.0 and rect.position.y >= 0.0 and rect.end.x <= view.size.x and rect.end.y <= view.size.y,
		"%s: the Help button is inside the screen" % label)


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var scene := _spawn()
	await _settle(4)
	scene.qa_reset(1)
	await _settle(2)

	# 1. One Help button, touch-sized and on screen, at both phone sizes.
	await _check_help_button(scene, Vector2i(414, 896), "414x896")
	await _check_help_button(scene, Vector2i(375, 667), "375x667")
	var helps := _help_buttons(scene)
	expect(helps.size() == 1, "the header has a Help button")
	if helps.size() != 1:
		quit(1)
		return
	var help: Button = helps[0]

	# 2. Opening: the sheet shows the rules, one key row per mark, and "Why?".
	help.grab_focus()
	await _settle(1)
	expect(_focus_owner() == help, "the Help button has focus before opening")
	help.pressed.emit()
	await _settle(3)
	expect(_sheet_open(scene), "the Help button opens the sheet")
	var texts := _sheet_texts(scene)
	expect(texts.has("How to play"), "the sheet has the How to play heading")
	for line in HelpSheet.STEPS:
		expect(texts.has(line), "the sheet has the step: %s" % line)
	for key in HelpSheet.KEYS:
		expect(texts.has(String(key[1])), "the key has a row for: %s" % String(key[1]))
	var rows := 0
	for node in scene.sheet_layer.find_children("*", "HBoxContainer", true, false):
		for key in HelpSheet.KEYS:
			if (node as Control).accessibility_name == String(key[1]):
				rows += 1
	expect(rows == HelpSheet.KEYS.size(), "the key has exactly one row per mark (%d rows)" % rows)
	expect(_why_text(scene) == "", "without a hint the sheet has no Why? part")

	# 3. Close: the sheet hides and focus goes back to the Help button.
	var close := scene.sheet_layer.find_child("HelpClose", true, false) as Button
	expect(close != null, "the sheet has a Close button named HelpClose")
	if close != null:
		close.pressed.emit()
	await _settle(2)
	expect(not _sheet_open(scene), "Close empties the sheet layer")
	expect(_focus_owner() == help, "Close returns focus to the Help button")

	# 4. After a hint, the board shows the hinted cell and Why? shows that hint's sentence.
	scene.hint()
	expect(scene.why_text() != "", "a hint stores its reason ")
	expect(scene.hint_cell >= 0, "the hint shows its move on the board")
	help.grab_focus()
	help.pressed.emit()
	await _settle(3)
	expect(_why_text(scene) == scene.why_text(), "after a hint, Why? shows it")

	# 5. A tap on the dimmed area closes the sheet and returns focus to Help.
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
	await _settle(2)
	expect(not _sheet_open(scene), "a tap outside the card closes the sheet")
	expect(_focus_owner() == help, "a tap outside the card returns focus to the Help button")

	# 6. Two-player mode opens the same sheet.
	scene.next_two = true
	scene.new_game()
	scene.hint()
	expect(scene.two_player and scene.why_text() != "", "a two-player hint stores its reason")
	help.grab_focus()
	help.pressed.emit()
	await _settle(3)
	expect(_sheet_open(scene) and _why_text(scene) == scene.why_text(), "two-player mode opens the help sheet with the hint's reason")
	scene.sheets.close_all()
	await _settle(2)
	expect(not _sheet_open(scene) and _focus_owner() == help, "two-player help closes and returns focus to Help")

	# 7. A new game clears the last hint's reason.
	scene.new_game()
	expect(scene.why_text() == "", "a new game clears the reason")

	# 8. With "Show legal moves" off, the sheet speaks of an empty square and has no dot anywhere;
	# with it on, all three are there (the rules in full, step 1 and the dot key row).
	const PLAIN_STEP := "Tap an empty square that traps their discs."
	const DOT_ROW := "Legal move: you can place a disc here"
	const DOTTED := "dotted"
	scene.set_legal_dots(false)
	await _settle(3)
	help = _help_buttons(scene)[0]
	help.grab_focus()
	help.pressed.emit()
	await _settle(3)
	var plain := _sheet_texts(scene)
	expect(_sheet_open(scene) and plain.has(PLAIN_STEP), "legal moves off: step 1 speaks of an empty square")
	expect(not plain.has(String(HelpSheet.STEPS[0])), "legal moves off: step 1 does not speak of a dotted square")
	expect(not plain.has(DOT_ROW), "legal moves off: the sheet has no legal-move row")
	var dotted_text := false
	for line in plain:
		if String(line).containsn(DOTTED):
			dotted_text = true
	expect(not dotted_text, "legal moves off: no label or name says dotted")
	var step_art: Control = null
	for node in scene.sheet_layer.find_children("*", "Control", true, false):
		if (node as Control).accessibility_name == "Picture of step 1":
			step_art = node
	var dots_in_picture := 0
	if step_art != null:
		for piece in step_art.get_children():
			if piece is DiscView and (piece as DiscView).legal:
				dots_in_picture += 1
	expect(step_art != null and dots_in_picture == 0, "legal moves off: step 1's picture has no dot")
	scene.sheets.close_all()
	await _settle(2)

	scene.set_legal_dots(true)
	await _settle(3)
	help = _help_buttons(scene)[0]
	help.grab_focus()
	help.pressed.emit()
	await _settle(3)
	var dotted := _sheet_texts(scene)
	expect(dotted.has(String(HelpSheet.STEPS[0])), "legal moves on: step 1 speaks of a dotted square")
	expect(dotted.has(DOT_ROW), "legal moves on: the sheet has the legal-move row")
	expect(not dotted.has(PLAIN_STEP), "legal moves on: step 1 does not speak of an empty square")
	scene.sheets.close_all()
	await _settle(2)

	await _free(scene)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("help sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
