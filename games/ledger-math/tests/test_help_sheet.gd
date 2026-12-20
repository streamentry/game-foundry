extends SceneTree
## "?" help sheet gate: the button exists in the header (44 px or larger, named Help), it
## opens a sheet that has three illustrated steps, a key row with an icon for every mark
## the page draws, and a "Why?" line that shows the last hint's reason. Close returns
## to play with focus back on "?". Also a text budget for the play screen with the sheet closed.
const HelpSheet = preload("res://scripts/help_sheet.gd")
const SCENE := "res://scenes/main.tscn"
const MARKS := ["blank", "written", "hatch", "balanced", "unequal", "hint", "struck"]
const BUDGET_WORDS := 60
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _words(node: Node) -> int:
	var n := 0
	if node is Control and not (node as Control).is_visible_in_tree():
		return 0
	if node is Label:
		n += (node as Label).text.split(" ", false).size()
	elif node is Button:
		n += (node as Button).text.split(" ", false).size()
	for c in node.get_children():
		n += _words(c)
	return n


func _find(node: Node, node_name: String) -> Node:
	if node.name == node_name:
		return node
	for c in node.get_children():
		var f := _find(c, node_name)
		if f != null:
			return f
	return null


func _run() -> void:
	var scene: Node = load(SCENE).instantiate()
	root.add_child(scene)
	await _settle(4)
	scene.qa_reset(7)
	await _settle(2)

	var help: Button = scene.help_btn
	expect(help != null and help.is_visible_in_tree(), "the ? button is in the header")
	expect(help.accessibility_name == "Help", "the ? button is named Help")
	expect(help.size.x >= 44.0 and help.size.y >= 44.0, "the ? button is at least 44 px")
	expect(help.text == "?", "the button shows a question mark")

	# Text budget with the sheet closed (coach panel already done after qa_reset).
	var words := _words(scene.page)
	expect(words <= BUDGET_WORDS, "play screen shows %d words (budget %d)" % [words, BUDGET_WORDS])
	expect(scene.sheet_layer.get_child_count() == 0, "no sheet is open before ? is tapped")

	help.pressed.emit()
	await _settle(3)
	expect(scene.sheet_layer.get_child_count() > 0, "tapping ? opens the sheet")
	var close := _find(scene.sheet_layer, "HelpClose")
	expect(close != null, "the sheet has a Close button")
	var kinds := {}
	for c in _collect_icons(scene.sheet_layer):
		kinds[c.get_meta("kind")] = c.accessibility_name
	for m in MARKS:
		expect(kinds.has(m), "key has an icon for the %s mark" % m)
		expect(String(kinds.get(m, "")) != "", "the %s icon has an accessible name" % m)
	for s in HelpSheet.STEPS:
		expect(kinds.has(s[0]), "step icon %s is drawn" % s[0])
	expect(HelpSheet.STEPS.size() == 3, "three rule steps")
	var why: Label = _find(scene.sheet_layer, "WhyLabel")
	expect(why != null and why.text == HelpSheet.NO_HINT, "Why? says to ask for a hint before one is used")
	if close != null and close.is_inside_tree():
		expect(close.has_focus(), "focus starts on Close")
		close.pressed.emit()
		await _settle(2)
	expect(scene.sheet_layer.get_child_count() == 0, "Close puts the sheet away")
	expect(help.has_focus(), "focus returns to the ? button")

	# After a hint, Why? carries that hint's reason.
	scene.hint_page()
	await _settle(2)
	expect(scene.last_why != "", "a hint records its reason")
	help.pressed.emit()
	await _settle(3)
	var why2: Label = _find(scene.sheet_layer, "WhyLabel")
	expect(why2 != null and why2.text == scene.last_why, "Why? shows the last hint's reason")
	scene.sheets.close_help()
	await _settle(2)
	expect(scene.sheet_layer.get_child_count() == 0, "sheet closes again")

	print("test_help_sheet: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _collect_icons(node: Node) -> Array:
	var out: Array = []
	if node.has_meta("kind"):
		out.append(node)
	for c in node.get_children():
		out.append_array(_collect_icons(c))
	return out
