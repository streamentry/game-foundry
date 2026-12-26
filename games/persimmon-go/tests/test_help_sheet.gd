extends SceneTree
## The "?" sheet: three illustrated steps, a key of every mark, "Why?" after a hint, the four
## words, one tap to close, and focus back on the "?" button. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _arts(node: Node) -> int:
	var n := 0
	for c in node.find_children("*", "Control", true, false):
		if c.get_script() == HelpArt:
			n += 1
	return n


func _run() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 6:
		await process_frame
	scene.instant = true
	scene.sheets.open_help()
	for i in 4:
		await process_frame
	var sheet: Node = scene.sheets.help_sheet()
	expect(sheet != null and sheet.name == "HelpSheet", "the ? button opens the help sheet")
	expect(_arts(sheet) >= 3 + HelpSheet.KEY.size(), "three steps and every key mark have a drawing")
	expect(sheet.get_tree().get_nodes_in_group("help_key").size() == HelpSheet.KEY.size(), "the key lists every mark on the board")
	expect(sheet.find_child("WhyLabel", true, false) == null, "no Why? before a hint")
	scene.sheets.close_sheets()
	scene.hint_why = "Why: test sentence."
	scene.sheets.open_help()
	for i in 3:
		await process_frame
	expect(scene.sheets.help_sheet().find_child("WhyLabel", true, false) != null, "Why? shows after a hint")
	var close := scene.sheets.help_sheet().find_child("CloseButton", true, false) as Button
	expect(close != null, "the sheet has a Close button")
	close.pressed.emit()
	for i in 3:
		await process_frame
	expect(scene.sheet_layer.get_child_count() == 0, "one tap closes the sheet")
	expect(scene.help_btn.has_focus(), "focus goes back to the ? button")
	scene.queue_free()
	Save.write(Save.defaults())
	print("help checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
