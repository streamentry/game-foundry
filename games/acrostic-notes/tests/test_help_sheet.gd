extends SceneTree
## The "?" button exists, explains every mark of the note, and closes back to play.
const Help = preload("res://scripts/help_sheet.gd")
var failures := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var help: Button = scene.find_child("HelpButton", true, false)
	check(help != null and help.accessibility_name == "Help", "the play screen has a Help button")
	if help != null:
		await process_frame
		check(help.size.x >= 44 and help.size.y >= 44, "Help is at least 44 pt")
		help.pressed.emit()
		await process_frame
		for entry in Help.KEY:
			check(scene.sheet_layer.find_child("Key_" + entry[0], true, false) != null, "help explains " + entry[0])
		var why: Label = scene.sheet_layer.find_child("Why", true, false)
		check(why != null and why.text.begins_with("No hint"), "Why says that no hint was used")
		scene._close_sheets()
		scene.level(0)
		scene.hint_letter()
		help.pressed.emit()
		await process_frame
		why = scene.sheet_layer.find_child("Why", true, false)
		check(why != null and why.text.begins_with("Letter "), "Why explains the last hint")
		scene._close_sheets()
		check(scene.sheet_layer.get_child_count() == 0, "help closes back to play")
		var quits := [0]
		scene.quit_app = func() -> void: quits[0] += 1
		help.pressed.emit()
		await process_frame
		await process_frame
		scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		check(scene.sheet_layer.get_child_count() == 0 and quits[0] == 0, "one Back key closes the sheet and does not quit")
		await process_frame
		await process_frame
		await process_frame
		scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		check(quits[0] == 1, "Back on the play screen leaves")
	scene.queue_free()
	await process_frame
	print("HELP_FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
