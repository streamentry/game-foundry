extends SceneTree
## Keep the game (ideas 2 and 3): a new game, another opponent, two players or flying asks first when
## a game with your stones in it would be replaced. "Keep playing" changes nothing and returns to the
## menu with focus on the control that was pressed. With no game in play, Flying keeps the menu open.
## Back on the question goes back to the menu. The backup carries sound, vibration, larger text and
## high contrast; an older backup changes none of them.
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


func _focus_name() -> String:
	var f: Control = root.gui_get_focus_owner()
	return f.name if f != null else ""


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
	s.instant = true

	# Nothing in play: the opponent changes at once and the menu closes.
	s.qa_reset(2)
	await _settle(2)
	expect(not s.in_play(), "a new game has no stone in play")
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Level_sharp")
	expect(s.data["level"] == "sharp" and s.sheet_layer.get_child_count() == 0, "a game with no stone of yours changes at once")

	# Flying with no game in play: the menu stays open, focused on the switch, and the game is new.
	s.sheets.open_menu()
	await _settle()
	var fly := _sheet(s, "FlyToggle") as CheckButton
	fly.grab_focus()
	fly.button_pressed = false
	await _settle(3)
	expect(s.data["fly"] == false and s.st["fly"] == false, "switching flying off applies to the new game")
	expect(_sheet(s, "MenuSheet") != null and _sheet(s, "RestartSheet") == null, "with no game in play the menu stays open")
	expect(_focus_name() == "FlyToggle", "and focus stays on Flying (%s)" % _focus_name())
	fly.button_pressed = true
	await _settle(3)
	expect(s.data["fly"] == true, "flying can be switched back on")

	# A game in play asks before any of these change, and Keep playing returns with the pressed control in focus.
	s.qa_mode("place")
	await _settle()
	var board: Dictionary = s.st.duplicate(true)
	var settings: Dictionary = s.data.duplicate(true)
	var saved := _save_text()
	expect(s.in_play() and saved != "", "the game in progress has a stone of yours")
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Level_gentle")
	expect(_sheet(s, "RestartSheet") != null and _sheet(s, "MenuSheet") == null, "a game in play asks before the opponent changes")
	expect(s.st == board and s.data == settings, "nothing changes while the question is open")
	await _press(s, "RestartNo")
	await _settle()
	expect(_sheet(s, "MenuSheet") != null and _sheet(s, "RestartSheet") == null, "Keep playing returns to the menu")
	expect(_focus_name() == "Level_gentle", "and focus goes back to the opponent that was pressed (%s)" % _focus_name())
	expect(s.st == board and s.data == settings and _save_text() == saved, "keeping the game changes neither the board, the settings nor the save file")

	# Flying in a game in play asks too, and Keep playing shows the real rule again.
	s.sheets.close_sheets()
	s.sheets.open_menu()
	await _settle()
	fly = _sheet(s, "FlyToggle") as CheckButton
	fly.grab_focus()
	fly.button_pressed = false
	await _settle(3)
	expect(_sheet(s, "RestartSheet") != null and s.data["fly"] == true, "switching flying in a game in play asks first")
	await _press(s, "RestartNo")
	await _settle()
	expect(_focus_name() == "FlyToggle", "Keep playing puts focus back on Flying (%s)" % _focus_name())
	expect((_sheet(s, "FlyToggle") as CheckButton).button_pressed == true, "and the switch shows the rule still in force")
	expect(s.st == board, "the game is kept")

	# New game and two players ask too, and keep the focus on what was pressed.
	s.sheets.close_sheets()
	s.sheets.open_menu()
	await _settle()
	await _press(s, "NewGame")
	expect(_sheet(s, "RestartSheet") != null, "New game asks in a game in progress")
	expect(s.sheets.back() and _sheet(s, "MenuSheet") != null and _sheet(s, "RestartSheet") == null, "Back on the question returns to the menu")
	await _settle(3)
	expect(_focus_name() == "NewGame", "and focus goes to New game (%s)" % _focus_name())
	await _press(s, "TwoPlayers")
	expect(_sheet(s, "RestartSheet") != null, "two players asks in a game in progress")
	await _press(s, "RestartNo")
	expect(_focus_name() == "TwoPlayers" and s.data["two"] == false, "Keep playing after two players focuses that switch and keeps one phone off")
	await _press(s, "NewGame")
	await _press(s, "RestartYes")
	expect(s.sheet_layer.get_child_count() == 0 and s.st["log"].size() <= 1, "Start a new game replaces the game and closes the menu")

	# Choosing the size, or any setting already chosen, only closes the menu.
	s.qa_play(1)
	s.sheets.open_menu()
	await _settle()
	await _press(s, "Level_%s" % s.data["level"])
	expect(s.sheet_layer.get_child_count() == 0, "the opponent already chosen just closes the menu")

	# Play again on the result sheet never asks.
	s.qa_mode("win")
	await _settle(4)
	await _press(s, "PlayAgain")
	expect(_sheet(s, "RestartSheet") == null and not R.is_over(s.st) and s.sheet_layer.get_child_count() == 0, "Play again starts at once")
	s.qa_mode("lose")
	await _settle(4)
	s.sheets.close_sheets()
	s.sheets.open_menu()
	await _settle()
	await _press(s, "NewGame")
	expect(_sheet(s, "RestartSheet") == null and s.sheet_layer.get_child_count() == 0, "New game from a finished game starts at once")

	# Backup: the display settings travel with it and come back.
	s.qa_mode("move")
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
	expect(s.status.get_theme_font_size("font_size") == int(round(18 * Display.LARGE_SCALE)), "the page shows Larger text at once")
	# A backup from before the settings were carried still restores, and changes no setting.
	var old := JSON.stringify({"game": "Millpond", "version": Save.VERSION, "state": s.data})
	Feedback.set_sound(true)
	expect(s.adopt_backup(old) and Feedback.sound_on, "an older backup restores and leaves the settings alone")

	Display.set_large_text(false)
	Display.set_high_contrast(false)
	Display.clear_saved()
	Feedback.set_sound(true)
	Feedback.set_haptics(true)
	s.queue_free()
	await _settle(2)
	_wipe()
	print("keep game checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
