extends SceneTree
## The menu's store links (idea 4) and Android's Back (ideas 2 and 4): the Privacy policy and Support
## buttons sit above Close, open their https address through the menu's replaceable opener and leave
## the menu open. Back closes the sheet on top first: languages go back to the menu on Language, a
## question about a new game or a restore goes back to the menu, and with none open the game is saved
## and left through the replaceable quit.
const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const MAIN := "res://scenes/main.tscn"
const PRIVACY := "https://runlumi.app/games/privacy/"
const SUPPORT := "https://runlumi.app/games/millpond/"
const MIN_PT := 43.5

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
		push_error("menu links watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _sheet(s: Node, node_name: String) -> Node:
	return s.sheet_layer.find_child(node_name, true, false)


func _focus_name() -> String:
	var f: Control = root.gui_get_focus_owner()
	return f.name if f != null else ""


func _check_link(s: Node, node_name: String, address: String, captured: Array) -> void:
	var b := _sheet(s, node_name) as Button
	expect(b != null, "the menu has a %s button" % node_name)
	if b == null:
		return
	expect(b.is_visible_in_tree() and b.size.y >= MIN_PT and b.text.strip_edges() != "", "%s is visible, labelled and at least 44 pt high" % node_name)
	captured.clear()
	b.pressed.emit()
	await _settle(2)
	expect(captured == [address], "%s opens %s (got %s)" % [node_name, address, str(captured)])
	expect(_sheet(s, "MenuSheet") != null and _sheet(s, node_name) != null, "the menu stays open after %s" % node_name)


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var s: Node = load(MAIN).instantiate()
	root.add_child(s)
	await _settle(4)
	s.qa_reset(1)
	await _settle(2)

	expect(Palette.PRIVACY_URL == PRIVACY and Palette.SUPPORT_URL == SUPPORT, "the store addresses are the runlumi.app pages")
	s.sheets.open_menu()
	await _settle(3)
	expect(_sheet(s, "MenuSheet") != null, "the menu opens")
	var close := _sheet(s, "CloseButton")
	var privacy := _sheet(s, "PrivacyButton")
	var support := _sheet(s, "SupportButton")
	expect(privacy != null and support != null and close != null and privacy.get_index() < close.get_index() and support.get_index() < close.get_index(), "the two links sit above Close")
	expect(support.get_index() + 1 == close.get_index(), "Support is directly above Close")

	var captured: Array = []
	s.sheets.open_url = func(address: String) -> void:
		captured.append(address)
	await _check_link(s, "PrivacyButton", PRIVACY, captured)
	await _check_link(s, "SupportButton", SUPPORT, captured)
	s.sheets.close_sheets()

	# Android's Back: sheets first, then the game is saved and left.
	var quits: Array = []
	s.quit_app = func() -> void:
		quits.append(1)
	expect(s.get_tree().quit_on_go_back == false, "Back is handled by the game, not by the system")
	s.sheets.open_menu()
	await _settle(3)
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle(2)
	expect(s.sheet_layer.get_child_count() == 0 and quits.is_empty(), "Back closes the menu first and does not quit")

	s.sheets.open_menu()
	await _settle(3)
	s.sheets.open_languages()
	await _settle(3)
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle(3)
	expect(_sheet(s, "MenuSheet") != null and _sheet(s, "LanguageSheet") == null, "Back from the languages goes to the menu")
	expect(_focus_name() == "LanguageButton", "and focus goes to Language (%s)" % _focus_name())
	s.sheets.close_sheets()

	# A question about a new game goes back to the menu, not out of the game.
	s.qa_play(1)
	s.sheets.open_menu()
	await _settle(3)
	s.sheets.confirm_restart({}, "NewGame")
	await _settle(3)
	expect(_sheet(s, "RestartSheet") != null, "the question about a new game is open")
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle(3)
	expect(_sheet(s, "MenuSheet") != null and _sheet(s, "RestartSheet") == null and quits.is_empty(), "Back from the question goes to the menu")
	expect(_focus_name() == "NewGame", "and focus goes to New game (%s)" % _focus_name())
	s.sheets.close_sheets()

	# A restore question goes back to the menu, on the Backup row.
	s.sheets.open_menu()
	await _settle(3)
	s.sheets.confirm_restore(Save.backup(s.data))
	await _settle(3)
	expect(_sheet(s, "RestoreSheet") != null, "the restore question is open")
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle(3)
	expect(_sheet(s, "MenuSheet") != null and _sheet(s, "RestoreSheet") == null and quits.is_empty(), "Back from the restore question goes to the menu")
	expect(_focus_name() == "BackupRestore", "and focus goes to Restore (%s)" % _focus_name())
	s.sheets.close_sheets()

	s.qa_mode("win")
	await _settle(4)
	expect(_sheet(s, "ResultSheet") != null, "the result sheet is open")
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle(3)
	expect(_sheet(s, "ResultSheet") == null and quits.is_empty(), "Back closes the result sheet like its other close")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))  # so only Back can write it again
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle(2)
	expect(quits.size() == 1, "with no sheet open, Back saves and leaves the game")
	expect(FileAccess.file_exists(Save.PATH), "and the game was saved")

	s.sheets.close_sheets()
	s.queue_free()
	await _settle(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("menu links checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
