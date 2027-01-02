extends SceneTree
## The "?": there on the play screen, opens, explains every kind and mark on the tray, closes back
## to play. Also the play screen's text budget: no rule text on it. Prints checks=N failures=M.

const Palette = preload("res://scripts/palette.gd")
const Tray = preload("res://scripts/tray.gd")
const Display = preload("res://scripts/kit/display.gd")
const WORD_BUDGET := 30
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		push_error("help sheet watchdog")
		quit(1))
	call_deferred("_run")


func _words(node: Node) -> int:
	var n := 0
	for c in node.find_children("*", "Control", true, false):
		var control := c as Control
		if control.is_visible_in_tree() and (control is Label or control is Button):
			n += str(control.get("text")).split(" ", false).size()
	return n


func _said(node: Node) -> String:
	var out := ""
	for l in node.find_children("*", "Label", true, false):
		out += (l as Label).text + "\n"
	return out


func _run() -> void:
	Display.clear_saved()
	root.size = Vector2i(375, 667)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	app.instant = true
	app.save_path = "user://help_test.json"
	root.add_child(app)
	for i in 6:
		await process_frame
	var button: Button = app.help_button
	expect(button.is_visible_in_tree() and button.size.x >= 44 and button.size.y >= 44, "a ? of 44 points")
	expect(button.accessibility_name != "", "it has a spoken name")
	var words := _words(app)
	expect(words <= WORD_BUDGET, "the play screen has %d words (budget %d)" % [words, WORD_BUDGET])
	for n in [7, 8, 9]:
		app.start_tray(n, false) if n < 9 else null
		if n == 9:
			app.data["tray"] = Tray.fresh(9, 7, 3)
			app.refresh()
		button.grab_focus()
		button.pressed.emit()
		for i in 3:
			await process_frame
		expect(app.sheets.kind == "help", "opens")
		var text := _said(app.sheets)
		for k in Tray.TRAYS[n]:
			expect(text.contains(app.I18n.t(Palette.NAMES[k])), "n=%d names the %s" % [n, Palette.NAMES[k]])
		for k in range(Tray.TRAYS[n], 7):
			expect(not text.contains(app.I18n.t(Palette.NAMES[k])), "n=%d leaves out the %s" % [n, Palette.NAMES[k]])
		for mark in ["Chalk mark: a button comes here", "Dot: the picked button can go here", "Stitched border: the hint"]:
			expect(text.contains(app.I18n.t(mark)), "explains: %s" % mark)
		expect(text.contains(app.I18n.t("Why that hint?")), "has the why")
		app.sheets.close()
		for i in 3:
			await process_frame
		expect(not app.sheets.is_open() and root.gui_get_focus_owner() == button, "closes back to the ?")
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://help_test.json"))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
