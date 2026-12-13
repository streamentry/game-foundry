extends SceneTree
## Fit evidence (QA checklist U2, U3, U5) on the first board and the last (largest) board,
## at 375x667 and 414x896, with the real scene and stretch "expand":
##   - every visible Control inside the scroll content lies inside the visible width;
##   - every visible button is at least 44 x 44 px (disabled ones included);
##   - every visible text control with text renders at 16 px or more.
## Motion is switched off for the measurement only, so boards are measured at rest.
## Prints the counts it checked.
const Display = preload("res://scripts/display.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/kakuro_rules.gd")
const MIN_PT := 44.0
const MIN_TEXT_PX := 16
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
var checks: int = 0
var failures: int = 0
var controls_checked: int = 0
var buttons_checked: int = 0
var texts_checked: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _is_text(node: Node) -> bool:
	return node is Label or node is BaseButton or node is LineEdit or node is TextEdit \
		or node is RichTextLabel


func _text_px(control: Control) -> int:
	if control is RichTextLabel:
		return control.get_theme_font_size("normal_font_size")
	return control.get_theme_font_size("font_size")


func _in_scroll(scene: Node, node: Node) -> bool:
	for scroller in scene.find_children("*", "ScrollContainer", true, false):
		if scroller.is_ancestor_of(node):
			return true
	return false


func _check_fit(scene: Node, label: String) -> void:
	var width: float = scene.get_viewport().get_visible_rect().size.x
	var outside: Array[String] = []
	var small_targets: Array[String] = []
	var small_text: Array[String] = []
	for node in scene.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or not _in_scroll(scene, c):
			continue
		controls_checked += 1
		var rect := c.get_global_rect()
		if rect.size.x > 0.0 and rect.size.y > 0.0 \
				and (rect.position.x < -1.0 or rect.end.x > width + 1.0):
			outside.append("%s %s spans %d-%d" % [c.get_class(), c.name,
				int(rect.position.x), int(rect.end.x)])
		if c is BaseButton:
			buttons_checked += 1
			if c.size.x + 0.5 < MIN_PT or c.size.y + 0.5 < MIN_PT:
				small_targets.append("%s \"%s\" %dx%d" % [c.get_class(),
					str(c.get("text")).left(20), int(c.size.x), int(c.size.y)])
		if _is_text(c) and not str(c.get("text")).strip_edges().is_empty():
			texts_checked += 1
			if _text_px(c) < MIN_TEXT_PX:
				small_text.append("%s \"%s\" at %d px" % [c.get_class(),
					str(c.get("text")).left(20), _text_px(c)])
	expect(outside.is_empty(), "%s: nothing outside the visible width; %s" % [label, ", ".join(outside.slice(0, 5))])
	expect(small_targets.is_empty(), "%s: buttons at least 44x44 px; small: %s" % [label, ", ".join(small_targets.slice(0, 5))])
	expect(small_text.is_empty(), "%s: text at least 16 px; small: %s" % [label, ", ".join(small_text.slice(0, 5))])


func _run() -> void:
	Display.clear_saved()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.size = SIZES[0]
	root.add_child(scene)
	await _settle(6)
	scene.motion.reduced_motion = true
	var last: int = Factory.COUNT - 1
	var boards := 0
	for size in SIZES:
		root.size = size
		await _settle(3)
		for index in [0, last]:
			scene.state["level"] = index
			scene.state["entries"] = Rules.empty_entries(Factory.make(index))
			scene._load_level()
			await _settle(4)
			boards += 1
			_check_fit(scene, "board %d at %dx%d" % [index + 1, size.x, size.y])
	expect(controls_checked > 0 and buttons_checked > 0 and texts_checked > 0, "fit test saw controls, buttons and text")
	scene.queue_free()
	await _settle(2)
	Display.clear_saved()
	print("fit checks=%d failures=%d boards=%d controls=%d buttons=%d texts=%d" % [
		checks, failures, boards, controls_checked, buttons_checked, texts_checked])
	quit(1 if failures > 0 else 0)
