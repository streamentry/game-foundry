extends "res://tests/harness.gd"
## Readability floor: on every named state each label and button is set at 16 px or more, the
## lines that are read while playing at 18 px or more, and nothing scrolls sideways on a phone
## 375 pt wide. Larger text makes every one of them a quarter larger.

const MIN_PX := 16


func _texty(node: Node) -> bool:
	return node is Label or node is BaseButton or node is LineEdit or node is TextEdit or node is RichTextLabel


func _px(c: Control) -> int:
	return c.get_theme_font_size("normal_font_size") if c is RichTextLabel else c.get_theme_font_size("font_size")


func run() -> void:
	label = "test_text_size"
	fresh()
	var main := await launch(Vector2i(375, 667))
	var seen := 0
	for state: String in Qa.MODES:
		await visit(main, state)
		var small: Array[String] = []
		for node in main.find_children("*", "Control", true, false):
			if not _texty(node):
				continue
			var c := node as Control
			if str(c.get("text")) == "":
				continue
			seen += 1
			if _px(c) < MIN_PX:
				small.append("%s at %d px" % [describe(c), _px(c)])
		expect(small.is_empty(), "%s: all text is at least %d px; too small: %s" % [state, MIN_PX, ", ".join(small.slice(0, 6))])
		for node in main.find_children("*", "ScrollContainer", true, false):
			expect(not (node as ScrollContainer).get_h_scroll_bar().visible, "%s: no horizontal scrolling (%s)" % [state, node.name])
	expect(seen > 150, "the states have text controls (%d looked at)" % seen)
	await visit(main, "mid")
	expect(_px(main.screen.status) >= 18, "the status line is 18 px or more (%d)" % _px(main.screen.status))
	expect(_px(main.screen.total) >= 36, "the total is a large numeral (%d)" % _px(main.screen.total))
	await visit(main, "help")
	var body_small := 0
	for node in main.sheet.body.find_children("*", "Label", true, false):
		if _px(node) < 18:
			body_small += 1
	expect(body_small == 0, "the help is read at 18 px or more (%d labels smaller)" % body_small)
	var before := {}
	await visit(main, "mid")
	for node in shown(main):
		if _texty(node) and str(node.get("text")) != "":
			before[node.get_path()] = _px(node)
	main.set_setting("larger_text", true)
	await settle(4)
	var grown := 0
	for path: NodePath in before:
		var c := main.get_node_or_null(path) as Control
		if c == null:
			continue
		expect(_px(c) >= int(before[path] * 1.2), "%s grows with Larger text (%d from %d)" % [describe(c), _px(c), before[path]])
		grown += 1
	expect(grown >= 5, "the play screen's text was compared (%d)" % grown)
	main.set_setting("larger_text", false)
	await quit_scene(main)
	fresh()
