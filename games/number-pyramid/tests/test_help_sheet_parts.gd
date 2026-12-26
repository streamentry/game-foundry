extends SceneTree
## The "?" sheet at 375x667 and 414x896, normal and Larger text, both modes: opens with focus on
## Close, lists every mark, shows the why, fits the screen, and closes by button, Back key and a tap
## on the dim part.
const HelpSheet = preload("res://scripts/help_sheet.gd")
const Display = preload("res://scripts/display.gd")

const JOURNEY_MARKS := [
	"A clue. It never changes.", "The stone you are writing on.", "This clue matches your numbers.",
	"These numbers do not add up.", "A sum you do not know yet.", "Part of a finished pyramid.",
]
const BIG_MARKS := [
	"A clue. It never changes.", "The stone you are writing on.", "These numbers do not add up.",
	"Part of a finished pyramid.",
]
const WHY := "The 9 forces the empty stone to be 4."
const EMPTY_WHY := "Tap Hint while you play. The reason will be here."

var checks := 0
var failures := 0
var closed_count := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _texts(node: Node) -> Array:
	var out: Array = []
	for label in node.find_children("*", "Label", true, false):
		out.append((label as Label).text)
	return out


func _check_layout(host: Control, sheet: Control, size: Vector2i, tag: String) -> void:
	var screen := Rect2(Vector2.ZERO, size)
	var close: Rect2 = sheet.close_button.get_global_rect()
	expect(close.size.x >= 44.0 and close.size.y >= 44.0, "%s: close is at least 44 px (%s)" % [tag, str(close.size)])
	expect(screen.encloses(close), "%s: close is on the screen" % tag)
	for label in sheet.find_children("*", "Label", true, false):
		var rect: Rect2 = (label as Label).get_global_rect()
		# The sheet scrolls vertically, so only the width is bounded here.
		expect(rect.position.x >= -0.5 and rect.end.x <= size.x + 0.5, "%s: %s fits the width" % [tag, (label as Label).text])
		expect(label.get_theme_font_size("font_size") >= 16, "%s: %s is at least 16 px" % [tag, (label as Label).text])
	for item in sheet.find_children("*", "Button", true, false):
		if (item as Button).text != "":
			expect((item as Button).get_theme_font_size("font_size") >= 16, "%s: button text is at least 16 px" % tag)


func _run_case(size: Vector2i, large: bool, mode: String) -> void:
	var tag := "%s %s %s" % [str(size), "larger" if large else "normal", mode]
	root.size = size
	root.content_scale_size = size
	Display.set_large_text(large)
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var sheet := HelpSheet.attach(host)
	sheet.closed.connect(func() -> void: closed_count += 1)
	sheet.open(mode, WHY)
	for i in 4:
		await process_frame
	Display.apply(host)
	for i in 2:
		await process_frame
	expect(sheet.visible, "%s: opens" % tag)
	expect(sheet.close_button.has_focus(), "%s: focus goes to Close" % tag)
	var texts := _texts(sheet)
	for mark in (JOURNEY_MARKS if mode == "journey" else BIG_MARKS):
		expect(mark in texts, "%s: mark listed: %s" % [tag, mark])
	expect(WHY in texts, "%s: the why is shown" % tag)
	expect("No timer and no penalty. Hints are free." in texts, "%s: the closing line" % tag)
	_check_layout(host, sheet, size, tag)

	sheet.close_button.pressed.emit()
	expect(not sheet.visible, "%s: closes by the button" % tag)

	sheet.open(mode, "")
	await process_frame
	expect(EMPTY_WHY in _texts(sheet), "%s: empty why shows the hint line" % tag)
	var back := InputEventKey.new()
	back.keycode = KEY_ESCAPE
	back.physical_keycode = KEY_ESCAPE
	back.pressed = true
	Input.parse_input_event(back)
	await process_frame
	expect(not sheet.visible, "%s: closes by Back" % tag)

	sheet.open(mode, WHY)
	await process_frame
	var dim: Control = sheet.get_child(0)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = Vector2(size.x * 0.5, 4)
	dim.gui_input.emit(tap)
	expect(not sheet.visible, "%s: closes by a tap on the dim part" % tag)
	# Kept alive but hidden: SafeArea holds a viewport signal on the frame until the app ends.
	host.visible = false
	await process_frame


func _run() -> void:
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		for large in [false, true]:
			for mode in ["journey", "big"]:
				await _run_case(size, large, mode)
	Display.set_large_text(false)
	expect(closed_count == 24, "closed fired once per close, 8 cases x 3 (got %d)" % closed_count)
	print("help sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
