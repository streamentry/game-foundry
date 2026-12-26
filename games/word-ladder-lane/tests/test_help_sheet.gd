extends SceneTree
## "?" and the pages behind the Menu: help explains every mark, the play screen stays nearly free of
## text, Back goes one page back, links go where they say, and focus returns to where it was.
const Milestones = preload("res://scripts/milestones.gd")
const BestClimbs = preload("res://scripts/best_climbs.gd")
const Sheets = preload("res://scripts/sheets.gd")
const WORD_BUDGET := 16
var checks := 0
var failures := 0
var opened: Array = []


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(40.0).timeout.connect(func() -> void:
		push_error("FAIL: help watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	Milestones.clear_all()
	BestClimbs.clear_all()


## Words of the interface on the play screen; the puzzle's own letters are not counted.
func _words(app: Control) -> int:
	var count := 0
	for node in app.game.find_children("*", "Control", true, false):
		if (node is Label or node is Button) and node.is_visible_in_tree() and not app.ladder.is_ancestor_of(node) and not app.wheel.is_ancestor_of(node):
			count += str(node.text).split(" ", false).size()
	return count


func _run() -> void:
	_clean()
	var app: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for i in 4:
		await process_frame
	app._set_reduced_motion(true, false)
	app.sheets.open_url = func(url: String) -> void: opened.append(url)
	expect(_words(app) <= WORD_BUDGET, "play screen stays within %d words (%d)" % [WORD_BUDGET, _words(app)])
	_check_help(app)
	await _check_why(app)
	await _check_menu(app)
	await _check_android_back(app)
	app.queue_free()
	await process_frame
	_clean()
	print("help and pages checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_help(app: Control) -> void:
	expect(app.help_button.accessibility_name == "Help", "the ? button is called Help")
	expect(minf(app.help_button.size.x, app.help_button.size.y) >= 44.0, "the ? button is a full target")
	app.help_button.pressed.emit()
	expect(app.sheets.is_open() and app.sheets.help.visible, "? opens the rules")
	var text := ""
	for node in app.sheets.help.find_children("*", "Label", true, false):
		text += str(node.text) + "\n"
	for group in [Sheets.STEPS, Sheets.KEY]:
		for line in group:
			expect(text.contains(line[1]), "help says: %s" % line[1])
			expect(app.sheets.help.find_child("*_" + line[0], true, false) != null, "help draws: %s" % line[0])
	expect(app.sheets.why_label.text == "No hint used on this ladder yet.", "Why? says when no hint was used")
	app.sheets.back()
	expect(not app.sheets.is_open() and app.help_button.has_focus(), "Back returns to the game and to ?")


func _check_why(app: Control) -> void:
	app.hint()
	app._open_help()
	expect(app.sheets.why_label.text.begins_with("Fewest steps from %s to %s: 2." % [app.level["start"], app.level["goal"]]), "Why? gives the reason (%s)" % app.sheets.why_label.text)
	app.sheets.back()
	app.undo()
	await process_frame


func _check_menu(app: Control) -> void:
	app.menu_button.pressed.emit()
	var sheets: Control = app.sheets
	for entry in sheets.menu.find_children("*", "Button", true, false):
		if entry.text == "Privacy policy" or entry.text == "Help and contact":
			entry.pressed.emit()
	expect(opened == [Sheets.PRIVACY_URL, Sheets.SUPPORT_URL], "links open the privacy policy and the help page (%s)" % str(opened))
	sheets.map_button.pressed.emit()
	await process_frame
	await process_frame
	expect(sheets.map_page.visible and not sheets.menu.visible, "All ladders opens the map")
	expect(sheets.lane_map.current_button().has_focus(), "the map opens at the ladder being played")
	var drawn: PackedVector2Array = sheets.lane_map.drawn_path
	for i in drawn.size():
		var stone: Control = sheets.lane_map._stones[i]
		expect(drawn[i].distance_to(stone.get_global_rect().get_center() - sheets.lane_map.global_position) < 1.0, "the path runs through stone %d" % (i + 1))
	expect(drawn.size() == 200, "the path joins all 200 stones (%d)" % drawn.size())
	sheets.back()
	expect(sheets.menu.visible and sheets.map_button.has_focus(), "Back from the map leads to the Menu")
	sheets.language_button.pressed.emit()
	await process_frame
	expect(sheets.languages.visible and sheets.language_buttons.has("") and sheets.language_buttons.has("en"), "the language list opens")
	sheets.back()
	sheets.back()
	expect(not sheets.is_open() and app.menu_button.has_focus(), "two steps back lead to the game")
	for word in app.level["route"]:
		app.qa_climb(word)
	expect(BestClimbs.steps_for(0) == 2, "a win remembers its steps")
	app._open_menu()
	app._open_map()
	sheets.lane_map.ladder_chosen.emit(1)
	await process_frame
	expect(int(app.state["level"]) == 1 and not sheets.is_open(), "a stone on the map opens its ladder")


func _check_android_back(app: Control) -> void:
	app._open_menu()
	app._open_map()
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(app.sheets.menu.visible, "Android Back: from the map to the Menu")
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not app.sheets.is_open(), "Android Back: from the Menu to the game")
	app.select(0)
	app.wheel.choose(posmod(app.wheel.top + 3, 26))
	expect(app._changed(), "a letter is being tried")
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not app._changed(), "Android Back drops the letter before it leaves the game")
	expect(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "Godot itself does not quit on Back")
	await process_frame
