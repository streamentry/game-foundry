extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Readability floor (QA checklist U2): every label, button and text field the
## real main scene builds renders at 16 px or larger, and the game still fits a
## 390-pt-wide phone without horizontal scrolling.
const MIN_PX := 16
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(15.0)
	watchdog.timeout.connect(func() -> void:
		push_error("text size test watchdog")
		quit(1))
	call_deferred("_run")


func _texty(node: Node) -> bool:
	return node is Label or node is BaseButton or node is LineEdit or node is TextEdit \
		or node is RichTextLabel


func _px(control: Control) -> int:
	if control is RichTextLabel:
		return control.get_theme_font_size("normal_font_size")
	return control.get_theme_font_size("font_size")


func _describe(control: Control) -> String:
	var text := str(control.get("text")) if control.get("text") != null else ""
	return "%s %s \"%s\"" % [control.get_class(), control.name, text.left(40)]


func _run() -> void:
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(6):
		await process_frame
	var seen := 0
	var small: Array[String] = []
	for node in scene.find_children("*", "Control", true, false):
		if not _texty(node):
			continue
		seen += 1
		var px := _px(node)
		if px < MIN_PX:
			small.append("%s at %d px" % [_describe(node), px])
	expect(seen > 0, "scene has text controls")
	expect(small.is_empty(), "all text is at least %d px; too small: %s" % [MIN_PX, ", ".join(small)])
	for node in scene.find_children("*", "ScrollContainer", true, false):
		var bar := (node as ScrollContainer).get_h_scroll_bar()
		expect(not bar.visible, "no horizontal scrolling at 390 pt (%s)" % node.name)
	scene.queue_free()
	await process_frame
	print("text size checks=%d failures=%d controls=%d" % [checks, failures, seen])
	quit(1 if failures > 0 else 0)
