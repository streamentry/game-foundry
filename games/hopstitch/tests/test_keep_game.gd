extends SceneTree
## Keep the game (idea 3): a new game, another opponent or a size asks first when a game with
## your moves in it would be replaced; "Keep what I have" changes nothing and returns to the menu
## with focus on the control that was pressed; the result sheet never asks. Android's Back is in
## test_menu_links.gd. The backup carries sound, vibration, larger text and high contrast.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const MAIN := "res://scenes/main.tscn"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("keep game watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in range(frames):
		await process_frame


func _sheet(s: Node, node_name: String) -> Node:
	return s.sheet_layer.find_child(node_name, true, false)


func _has_label(s: Node, text: String) -> bool:
	return s.sheet_layer.find_children("*", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text == text)


func _press(s: Node, node_name: String) -> void:
	var b := _sheet(s, node_name) as Button
	expect(b != null, "the sheet has %s" % node_name)
	if b != null:
		b.pressed.emit()
	await _settle(3)


func _save_text() -> String:
	return FileAccess.get_file_as_string(Save.PATH)


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run() -> void:
	_wipe()
	Display.clear_saved()
	root.size = Vector2i(414, 896)
	var s: Node = load(MAIN).instantiate()
	root.add_child(s)
	await _settle(4)

	# A game nobody has moved in changes at once.
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Sides_6")
	expect(_sheet(s, "ConfirmSheet") == null and s.data["n"] == 6 and s.st["n"] == 6, "a game with no move of yours changes at once")

	# A game with a move by you asks first, and Keep what I have changes nothing.
	s.qa_mode("mid")
	await _settle()
	var board: Dictionary = s.st.duplicate(true)
	var settings: Dictionary = s.data.duplicate(true)
	var saved := _save_text()
	expect(saved != "" and 0 in board["by"], "the game in progress has a move by you")
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Sides_4")
	expect(_sheet(s, "ConfirmSheet") != null and _sheet(s, "MenuSheet") == null, "a game in progress asks first")
	expect(_has_label(s, "New game") and _has_label(s, "This ends the game you are playing."), "the question is the one agreed")
	expect(_sheet(s, "StartNew") != null and _sheet(s, "KeepGame") != null, "the question offers New game and Keep what I have")
	expect(s.st == board and s.data == settings, "nothing changes while the question is open")
	await _press(s, "KeepGame")
	await _settle()
	expect(_sheet(s, "MenuSheet") != null and _sheet(s, "ConfirmSheet") == null, "Keep what I have returns to the menu")
	var focus: Control = root.gui_get_focus_owner()
	expect(focus != null and focus.name == "Sides_4", "and focus goes back to the size that was pressed")
	expect(s.st == board and s.data == settings and _save_text() == saved, "keeping the game changes neither the board, the settings nor the save file")

	# New game asks in the same way, and its own confirmation replaces the game.
	s.sheets.close_sheets()
	s.sheets.open_menu()
	await _settle()
	await _press(s, "NewGame")
	expect(_sheet(s, "ConfirmSheet") != null, "New game asks in a game in progress")
	expect(s.sheets.back() and _sheet(s, "MenuSheet") != null and _sheet(s, "ConfirmSheet") == null, "Back on the question returns to the menu")
	await _press(s, "NewGame")
	await _press(s, "StartNew")
	expect(s.sheet_layer.get_child_count() == 0 and s.my_moves() == 0, "New game replaces the game and closes the menu")

	# Choosing the setting already chosen only closes the menu, even in a game in progress.
	s.qa_play_moves(1)
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Sides_%d" % s.data["n"])
	expect(s.sheet_layer.get_child_count() == 0 and _sheet(s, "ConfirmSheet") == null, "the chosen size just closes the menu")

	# Another opponent asks too, and keeping the game keeps the opponent.
	s.qa_reset(9, 4, "steady")
	s.qa_play_moves(4)
	var level_before: String = s.data["level"]
	var moves_before: int = s.st["by"].size()
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Level_gentle")
	expect(_sheet(s, "ConfirmSheet") != null and level_before == "steady", "another opponent asks in a game in progress")
	await _press(s, "KeepGame")
	expect(s.data["level"] == "steady" and s.st["by"].size() == moves_before, "and keeping the game keeps the opponent")
	s.sheets.close_sheets()

	# Play again on the result sheet never asks, and a finished game never asks either.
	s.qa_mode("win")
	await _settle(4)
	await _press(s, "PlayAgain")
	expect(_sheet(s, "ConfirmSheet") == null and not R.is_over(s.st) and s.sheet_layer.get_child_count() == 0, "Play again starts at once")
	s.qa_mode("lose")
	await _settle(4)
	s.sheets.close_sheets()
	s.sheets.open_menu()
	await _settle()
	await _press(s, "NewGame")
	expect(_sheet(s, "ConfirmSheet") == null and s.sheet_layer.get_child_count() == 0, "New game from a finished game starts at once")

	# Backup: the display settings travel with it and come back.
	s.qa_mode("mid")
	await _settle()
	Feedback.set_sound(false)
	Feedback.set_haptics(false)
	Display.set_large_text(true)
	Display.set_high_contrast(true)
	s.persist()
	var text := Save.backup(s.data)
	var parsed: Variant = JSON.parse_string(text)
	expect(parsed is Dictionary and parsed.get("display") == {"sound": false, "vibration": false, "larger_text": true, "high_contrast": true}, "the backup carries sound, vibration, larger text and high contrast")
	Feedback.set_sound(true)
	Feedback.set_haptics(true)
	Display.set_large_text(false)
	Display.set_high_contrast(false)
	expect(s.adopt_backup(text), "the backup restores")
	expect(not Feedback.sound_on and not Feedback.haptics_on and Display.large_text and Display.high_contrast, "restoring applies the settings")
	expect(s.title_label.get_theme_font_size("font_size") == int(round(25 * Display.LARGE_SCALE)), "the page shows Larger text at once")
	# A backup from before the settings were carried still restores, and changes no setting.
	var old := JSON.stringify({"game": "Hopstitch", "version": Save.VERSION, "state": s.data})
	Feedback.set_sound(true)
	expect(s.adopt_backup(old) and Feedback.sound_on, "an older backup restores and leaves the settings alone")

	Display.clear_saved()
	Feedback.set_sound(true)
	Feedback.set_haptics(true)
	s.queue_free()
	await _settle(2)
	_wipe()
	print("keep game checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

