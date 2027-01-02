extends SceneTree
## Playing through the real scene: picking up and moving, refusals, take back, hint, sheets, a new
## tray, a full tray, the back key, backup and restore, and the saved tray after a restart.
## Also the layout at phone sizes: every square and key at least 44 points and on screen.
## Prints checks=N failures=M.

const Tray = preload("res://scripts/tray.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const PATH := "user://tray.json"
var checks := 0
var failures := 0
var app: Node


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("flow watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _clear() -> void:
	for f in [PATH, PATH + ".new", PATH + ".bad"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _open_app(size: Vector2i) -> void:
	root.size = size
	app = load("res://scenes/main.tscn").instantiate()
	app.instant = true
	root.add_child(app)
	await _settle(6)


func _close_app() -> void:
	app.queue_free()
	await _settle(3)


## Presses a button on the open sheet, or on the table when none is open.
func _press(text_key: String) -> bool:
	var where: Node = app.sheets if app.sheets.is_open() else app
	for node in where.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and not b.disabled and (b.text == text_key or b.text == app.I18n.t(text_key)):
			b.pressed.emit()
			return true
	return false


## Put a known tray on the table: four squares of kind 1 in the top row and a fifth below.
func _stage_line() -> Dictionary:
	var s := Tray.fresh(8, 6, 5)
	s["board"].fill(Tray.EMPTY)
	for c in 4:
		s["board"][c] = 1
	s["board"][3 * 8 + 4] = 1
	s["board"][7 * 8 + 7] = 2
	s["board"][7 * 8 + 5] = 3
	s["next"] = [[0, 48], [0, 49], [0, 50]]
	app.data["tray"] = s
	app.data["back"] = []
	app.data["card_high"] = 0
	app.data["ended"] = false
	app.refresh()
	return {"from": 3 * 8 + 4, "to": 4}


func _run() -> void:
	Display.clear_saved()
	_clear()
	await _open_app(Vector2i(375, 667))
	expect(app.data["tray"]["board"].size() == 64, "a first run shows the wide tray")
	expect(FileAccess.get_file_as_string("res://scripts/main.gd").contains("quit_on_go_back = false"), "back is handled here")
	var m := _stage_line()
	app.on_square(m["from"])
	expect(app.picked == m["from"] and app.reach.has(m["to"]), "picking up marks where it can go")
	expect(app.board.squares[m["to"]].can_reach, "the mark is on the square")
	expect(app.board.squares[m["from"]].accessibility_name.contains("picked up"), "and it is said aloud")
	app.on_square(m["from"])
	expect(app.picked == -1 and app.reach.is_empty(), "tapping it again puts it down")
	app.on_square(10)
	expect(app.picked == -1 and app.status == "Tap a button first.", "an empty square first says so")
	app.on_square(m["from"])
	app.on_square(m["to"])
	expect(int(app.data["tray"]["score"]) == 10 and int(app.data["tray"]["sewn"]) == 5, "the line is sewn and counted")
	expect(app.status_label.text.contains("5"), "the line says so: %s" % app.status_label.text)
	expect(app.score_label.text.contains("10"), "the score shows")
	expect(int(app.data["best"]["8"]["own"]) == 10, "best kept")

	# Take back, and the tray is as before.
	expect(not app.back_button.disabled, "take back is on")
	app.back_button.pressed.emit()
	expect(int(app.data["tray"]["score"]) == 0 and int(app.data["tray"]["board"][m["from"]]) == 1, "the move is taken back")
	expect(app.back_button.disabled, "nothing more to take back")

	# A walled-in button and an unreachable square.
	var t: Dictionary = app.data["tray"]
	t["board"].fill(Tray.EMPTY)
	for c in [0, 1, 8]:
		t["board"][c] = 2
	t["board"][63] = 3
	app.refresh()
	app.on_square(0)
	expect(app.status == "This button is walled in.", "says it is walled in")
	app.on_square(0)
	for c in [48, 49, 50, 51, 52, 53, 54, 55]:
		t["board"][c] = 4
	app.refresh()
	app.on_square(63)
	app.on_square(10)
	expect(app.status == "No way through to that square.", "says there is no way: %s" % app.status)

	# A hint shows two squares and keeps its reason for the help sheet.
	_stage_line()
	app.hint_button.pressed.emit()
	expect(not app.hint.is_empty() and app.board.squares[app.hint["from"]].hint == 1 and app.board.squares[app.hint["to"]].hint == 2,
		"the hint is on the tray")
	expect(app.why.contains("5"), "and its reason is kept: %s" % app.why)
	app.help_button.pressed.emit()
	expect(app.sheets.kind == "help", "the ? opens the rules")
	var said := ""
	for l in app.sheets.find_children("*", "Label", true, false):
		said += (l as Label).text + "\n"
	expect(said.contains(app.why), "the sheet tells why")
	expect(_press("Settings"), "settings are behind it")
	expect(app.sheets.kind == "settings", "settings open")
	await _settle(3)
	var names := []
	for b in app.sheets.find_children("*", "BaseButton", true, false):
		names.append(str(b.get("text")))
	for want in ["Reduce motion", "Sound", "Vibration", "Larger text", "High contrast", "Privacy policy", "Copy a backup"]:
		expect(want in names or app.I18n.t(want) in names, "setting present: %s" % want)
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not app.sheets.is_open(), "back closes the sheet")

	# A hint stays while it is followed, and goes with the move.
	var stage := _stage_line()
	app.on_hint()
	var from: int = app.hint["from"]
	var to: int = app.hint["to"]
	app.on_square(to)
	expect(not app.hint.is_empty(), "tapping where it should go keeps the hint")
	app.on_square(from)
	expect(app.picked == from and not app.hint.is_empty() and app.board.squares[to].hint == 2, "picking the button up keeps it too")
	app.on_square(to)
	expect(app.hint.is_empty() and app.why == "" and int(app.data["tray"]["score"]) == 10, "the move clears the hint and its reason")

	# A card filled exactly stays full until the next button goes on.
	expect(app._on_card(0) == 0 and app._on_card(5) == 5 and app._on_card(20) == 20 and app._on_card(21) == 1, "places filled")

	# Restoring never lowers a best score.
	var low: String = Save.backup(app.data)
	app.data["best"]["8"]["own"] = 900
	app.clipboard_get = func() -> String: return low
	app.restore_backup()
	expect(int(app.data["best"]["8"]["own"]) == 900, "the higher best is kept")
	app.sheets.close()

	# Right-to-left languages mirror the chrome but never what moves over the tray.
	app.set_language("ar")
	app.sheets.close()
	await _settle(4)
	for moving in [app.board._mover, app.board._thread]:
		expect(moving.global_position.is_equal_approx(app.board.global_position), "moving things start at the tray: %s" % str(moving.global_position))
	app.set_language("en")
	app.sheets.close()
	await _settle(4)

	# The ways out of a sheet are on screen without scrolling.
	for open_sheet in [app.on_help, app.sheets.settings, app.on_new]:
		open_sheet.call()
		await _settle(4)
		var shown := Rect2(Vector2.ZERO, app.get_viewport_rect().size)
		var inside := 0
		for b in app.sheets.footer.find_children("*", "Button", true, false):
			if shown.encloses((b as Button).get_global_rect()):
				inside += 1
		expect(inside >= 1, "%s: its buttons are in view" % app.sheets.kind)
		app.sheets.close()
		await _settle(2)

	# Backup and restore through the clipboard.
	var board_text := ""
	var held := {"text": ""}
	app.clipboard_set = func(text: String) -> void: held["text"] = text
	app.clipboard_get = func() -> String: return held["text"]
	board_text = JSON.stringify(app.data["tray"]["board"])
	app.copy_backup()
	expect(held["text"].contains("spare-buttons"), "a backup is copied")
	app.start_tray(7, false)
	expect(app.data["tray"]["board"].size() == 49 and app.board.squares.size() == 49, "a small tray")
	app.restore_backup()
	expect(JSON.stringify(app.data["tray"]["board"]) == board_text, "restored as it was")
	held["text"] = "nonsense"
	app.restore_backup()
	expect(app.settings_note == app.I18n.t("That is not a Spare Buttons backup."), "a wrong paste is refused")
	app.sheets.close()
	await _settle(4)

	# A new tray: sizes, and the classic one only where squares stay large.
	app.on_new()
	expect(app.sheets.kind == "new", "the choice of trays")
	var classic: Button = null
	for b in app.sheets.find_children("*", "Button", true, false):
		if (b as Button).text == app.I18n.t("Classic: 9 by 9, seven kinds"):
			classic = b
	expect(classic != null and classic.disabled, "9 by 9 is off on a 375 point screen")
	expect(not app.wide_enough(9) and app.wide_enough(8), "width decides")
	expect(_press("Today's tray"), "today's tray starts")
	expect(app.data["tray"]["daily"] == app.today() and not app.sheets.is_open(), "dated, and the sheet closes")

	# A full tray shows the end sheet, and can be taken back.
	var f: Dictionary = app.data["tray"]
	for row in 8:
		for col in 8:
			f["board"][row * 8 + col] = (col + 2 * row) % 5
	f["board"][0] = Tray.EMPTY
	f["next"] = [[0, 1]]
	app.data["back"] = []
	app.data["ended"] = false
	app.refresh()
	app.on_square(1)
	app.on_square(0)
	expect(app.data["tray"]["over"] and app.sheets.kind == "over", "the tray is full")
	expect(_press("Take back"), "take back from the end sheet")
	expect(not app.data["tray"]["over"] and not app.sheets.is_open(), "and play goes on")

	# Back quits only from the bare table.
	var quits := []
	app.quit_app = func() -> void: quits.append(1)
	await _settle(3)
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(quits.size() == 1, "back leaves the game")

	# The tray is there after a restart.
	var kept := JSON.stringify(app.data["tray"])
	await _close_app()
	await _open_app(Vector2i(375, 667))
	expect(JSON.stringify(app.data["tray"]) == kept, "the same tray after a restart")
	await _close_app()

	# Layout: squares and keys are 44 points or more and on screen, Larger text off and on.
	for size in [Vector2i(375, 667), Vector2i(414, 896), Vector2i(1024, 1366)]:
		for large in [false, true]:
			for n in [7, 8, 9]:
				Display.set_large_text(large)
				_clear()
				await _open_app(size)
				if n == 9 and not app.wide_enough(9):
					await _close_app()
					continue
				app.start_tray(n, false)
				await _settle(4)
				var label := "%dx%d n=%d%s" % [size.x, size.y, n, " large" if large else ""]
				var smallest := 999.0
				for sq in app.board.squares:
					smallest = minf(smallest, minf(sq.size.x, sq.size.y))
				expect(smallest >= 44.0, "%s: squares %d points" % [label, int(smallest)])
				var screen := Rect2(Vector2.ZERO, app.get_viewport_rect().size)
				var outside: Array[String] = []
				for c in app.find_children("*", "Control", true, false):
					var control := c as Control
					if control.is_visible_in_tree() and (control is BaseButton or control is Label):
						if not screen.grow(1.0).encloses(control.get_global_rect()):
							outside.append("%s %s %s" % [control.get_class(), str(control.get("text")).left(20), str(control.get_global_rect())])
				expect(outside.is_empty(), "%s: on screen; %s" % [label, ", ".join(outside.slice(0, 3))])
				for b in [app.help_button, app.back_button, app.hint_button, app.new_button]:
					expect(b.size.x >= 44 and b.size.y >= 44, "%s: key %s is %s" % [label, b.text, str(b.size)])
				await _close_app()
	Display.set_large_text(false)
	Display.clear_saved()
	_clear()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
