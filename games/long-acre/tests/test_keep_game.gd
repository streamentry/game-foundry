extends SceneTree
## Keep the game (idea 3): a new game, another opponent, size or two players asks first when a
## game in progress would be replaced; "Keep playing" changes nothing; the result sheet and look
## back never ask. The backup carries sound, vibration, larger text and high contrast.
const Save = preload("res://scripts/save.gd")
const R = preload("res://scripts/rules.gd")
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
	var watchdog := create_timer(120.0)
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

	# A board nobody has planted on changes at once.
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Size_7")
	expect(_sheet(s, "ConfirmSheet") == null and s.data["n"] == 7 and s.st["n"] == 7, "a fresh board changes at once")

	# A game with a hedge by you asks first, and Keep playing changes nothing.
	s.qa_mode("mid")
	await _settle()
	var board: Dictionary = s.st.duplicate(true)
	var settings: Dictionary = s.data.duplicate(true)
	var saved := _save_text()
	expect(saved != "" and 0 in board["by"], "the game in progress has a hedge by you")
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Size_6")
	expect(_sheet(s, "ConfirmSheet") != null and _sheet(s, "MenuSheet") == null, "a game in progress asks first")
	expect(_has_label(s, "Start a new game?") and _has_label(s, "The game on the field is not finished."), "the question is the one agreed")
	expect(_sheet(s, "ConfirmYes") != null and _sheet(s, "ConfirmNo") != null, "the question offers New game and Keep playing")
	expect(s.st == board and s.data == settings, "nothing changes while the question is open")
	await _press(s, "ConfirmNo")
	await _settle()
	expect(_sheet(s, "MenuSheet") != null and _sheet(s, "ConfirmSheet") == null, "Keep playing returns to the menu")
	expect(root.gui_get_focus_owner() != null and root.gui_get_focus_owner().name == "Size_6", "and focus goes back to the size that was chosen")
	expect(s.st == board and s.data == settings and _save_text() == saved, "Keep playing changes neither the board, the settings nor the save file")

	# New game replaces the game at once.
	s.sheets.close_sheets()
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Size_6")
	await _press(s, "ConfirmYes")
	expect(s.data["n"] == 6 and s.st["n"] == 6 and s.sheet_layer.get_child_count() == 0, "New game replaces the game and closes the menu")

	# Choosing the option already chosen only closes the menu, even in a game in progress.
	s.qa_play_moves(1)
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Size_6")
	expect(s.sheet_layer.get_child_count() == 0 and s.data["n"] == 6, "the chosen size just closes the menu")

	# New game and another opponent ask too; Back on the question returns to the menu.
	s.sheets.open_menu()
	await _settle()
	await _press(s, "NewGame")
	expect(_sheet(s, "ConfirmSheet") != null, "New game asks in a game in progress")
	expect(s.sheets.back() and _sheet(s, "MenuSheet") != null and _sheet(s, "ConfirmSheet") == null, "Back on the question returns to the menu")
	s.sheets.close_sheets()

	# Two players: any hedge counts, and the question keeps the chosen opponent off.
	s.data["two"] = true
	s.qa_reset(9)
	s.qa_play_moves(4)
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Level_gentle")
	expect(_sheet(s, "ConfirmSheet") != null and s.data["two"], "two players: a hedge in progress asks before the opponent changes")
	await _press(s, "ConfirmNo")
	expect(s.data["two"] and s.st["by"].size() == 4, "and keeping the game keeps the two-player board")
	s.sheets.close_sheets()

	# Play again on the result sheet never asks; Look back through New game never asks.
	s.data["two"] = false
	s.qa_mode("win")
	await _settle(4)
	await _press(s, "PlayAgain")
	expect(_sheet(s, "ConfirmSheet") == null and not s.is_done() and s.sheet_layer.get_child_count() == 0, "Play again starts at once")
	s.qa_mode("lose")
	await _settle(4)
	s.sheets.close_sheets()
	s.walk_ui.go_to(2)
	s.sheets.open_menu()
	await _settle()
	await _press(s, "NewGame")
	expect(_sheet(s, "ConfirmSheet") == null and s.walk_at == -1 and not s.data["practice"], "New game from look back starts at once")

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
	expect(s.title_label.get_theme_font_size("font_size") == int(round(26 * Display.LARGE_SCALE)), "the page shows Larger text at once")
	# A backup from before the settings were carried still restores, and changes no setting.
	var old := JSON.stringify({"game": "Long Acre", "version": 1, "state": s.data})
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
