extends SceneTree
## The "?": on the play screen, opens, explains every sign, says why the last hint holds, closes back
## to play. Also the play screen's text budget. Prints checks=N failures=M.

const Display = preload("res://scripts/kit/display.gd")
const WORD_BUDGET := 20
const MUST := ["Equal digits never touch, not even at a corner.", "Inlaid: this digit was there from the start", "Zigzag: this digit breaks a rule",
	"Frame: the square you chose, or the hint's", "Dashes and letters: the squares that prove the hint", "Ring: the same digit as the one you chose",
	"Undo", "Erase", "Notes: small digits for what could fit", "Hint: where to look, then the digit", "Panels: 180 in six drawers, and one for today", "Why that hint?"]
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


func _texts(node: Node) -> Array:
	return node.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree() and (c is Label or c is Button)).map(func(c: Control) -> String: return str(c.get("text")))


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
	expect(button.is_visible_in_tree() and button.size.x >= 44 and button.size.y >= 44 and button.accessibility_name != "", "a ? of 44 points with a spoken name")
	for b in [app.shelf_button, app.undo_button, app.erase_button, app.notes_button, app.hint_button]:
		expect(b.accessibility_name != "" and b.size.x >= 44 and b.size.y >= 44, "every sign has a spoken name and 44 points")
	var words := 0
	for t in _texts(app):
		words += t.split(" ", false).size()
	expect(words <= WORD_BUDGET, "the play screen has %d words (budget %d)" % [words, WORD_BUDGET])
	for hinted in [false, true]:
		if hinted:
			app.on_hint()
		button.grab_focus()
		button.pressed.emit()
		for i in 3:
			await process_frame
		var said := "\n".join(PackedStringArray(_texts(app.sheets)))
		for m in MUST:
			expect(said.contains(m), "explains: %s" % m)
		expect(not hinted or said.contains(app.why), "gives the reason for the hint")
		app.sheets.close_button.pressed.emit()
		for i in 3:
			await process_frame
		expect(not app.sheets.is_open() and root.gui_get_focus_owner() == button, "closes back to the ?")
	app.queue_free()
	await process_frame
	if FileAccess.file_exists("user://help_test.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://help_test.json"))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

