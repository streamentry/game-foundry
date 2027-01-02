extends SceneTree
## The real screen from first launch on: a whole panel by taps, hints in three taps, notes, the next
## panel, leaving and coming back, Back on Android, backup, language. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Shelf = preload("res://scripts/shelf.gd")
const PATH := "user://flow_test.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)



func _initialize() -> void:
	create_timer(50.0).timeout.connect(func() -> void:
		push_error("flow watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _start() -> Node:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	app.instant = true
	app.save_path = PATH
	app.review = app.ReviewBridge.new("user://flow_review.json")
	root.add_child(app)
	await _settle(5)
	return app


func _clean() -> void:
	for f in [PATH, PATH + ".bad", "user://flow_review.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _run() -> void:
	_clean()
	root.size = Vector2i(375, 667)
	var app := await _start()
	expect(app.data["at"] == "0-0" and app.status_label.text != "", "a first launch has a panel and one line to start with")
	expect(app.view.side() >= 44.0, "squares of 44 points or more")
	app.on_digit(1)
	expect(app.status_label.text == "Tap a square first." and not app.bench.can_undo(), "a digit without a square asks for one")

	# The whole first panel by taps.
	var b = app.bench
	for i in b.values.size():
		if b.values[i] == 0:
			app.view.squares[i].pressed.emit()
			app.digit_keys[b.panel["solution"][i] - 1].pressed.emit()
	await _settle()
	expect(b.is_done() and app.next_button.visible and not app.pad.visible, "finished: the way on takes the place of the digits")
	expect(app.data["finished"] == 1 and app.review.completions() == 1, "one finished panel is counted")
	expect(Save.state_of(Save.load_from(PATH), "0-0") == "done", "and saved")
	app.undo_button.pressed.emit()
	expect(not b.is_done() and app.pad.visible, "undo opens it again")
	app.on_hint()
	app.on_hint()
	app.on_hint()
	expect(b.is_done() and app.data["finished"] == 1, "finishing it again counts once")
	app.next_button.pressed.emit()
	await _settle()
	expect(app.data["at"] == "0-1", "on to the next")

	# A hint: the square, the digit, set.
	b = app.bench
	app.hint_button.pressed.emit()
	var cell: int = app.hint["cell"]
	expect(app.view.framed == cell and app.view.ghost == 0 and b.values[cell] == 0, "first tap frames a square and gives nothing away")
	expect(app.why != "", "the reason is ready")
	app.hint_button.pressed.emit()
	expect(app.view.ghost == b.panel["solution"][cell] and b.values[cell] == 0, "second tap names the digit")
	app.help_button.pressed.emit()
	expect(app.sheets.kind == "help", "help opens over a hint")
	app.sheets.close()
	expect(not app.hint.is_empty(), "and the hint is still there")
	app.hint_button.pressed.emit()
	expect(b.values[cell] == b.panel["solution"][cell] and app.hint.is_empty(), "third tap sets it")

	# Notes.
	app.notes_button.pressed.emit()
	var open_cell: int = b.values.find(0)
	app.chosen = -1
	app.view.squares[open_cell].pressed.emit()
	app.digit_keys[0].pressed.emit()
	expect(b.notes[open_cell] == 1 and b.values[open_cell] == 0, "a note, not a digit")
	app.notes_button.pressed.emit()
	# A digit too large for the piece cannot be pressed.
	for i in b.values.size():
		if b.values[i] == 0 and b.panel["sizes"][i] < 5:
			app.chosen = i
			app.refresh()
			expect(app.digit_keys[4].disabled, "no 5 in a piece of %d" % b.panel["sizes"][i])
			break

	# Leave in the middle and come back.
	var was := [b.values.duplicate(), b.notes.duplicate()]
	app.queue_free()
	await _settle()
	app = await _start()
	expect(app.data["at"] == "0-1" and [app.bench.values, app.bench.notes] == was, "back where it was left, notes included")

	# The shelf, today's panel, and the way back from it.
	app.shelf_button.pressed.emit()
	expect(app.sheets.kind == "shelf", "the shelf opens")
	app.sheets.shelf(5)
	app.open_panel(app.today_key())
	await _settle()
	expect(Shelf.is_daily(app.data["at"]) and not app.sheets.is_open(), "today's panel is on the bench")
	while not app.bench.is_done():
		app.on_hint()
	app.on_next()
	expect(app.data["at"] == "0-1", "after it comes the first panel not finished")

	# Android reports one press of Back twice within a frame.
	var left := [0]
	app.quit_app = func() -> void: left[0] += 1
	app.on_help()
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not app.sheets.is_open() and left[0] == 0, "one Back closes the sheet and stays")
	await _settle(4)
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(left[0] == 1, "the next Back leaves")

	# Backup and restore.
	var clip := [""]
	app.clipboard_set = func(t: String) -> void: clip[0] = t
	app.clipboard_get = func() -> String: return clip[0]
	app.copy_backup()
	expect(not Save.parse(clip[0]).is_empty(), "the backup is a save")
	var good: String = clip[0]
	clip[0] = "hello"
	app.restore_backup()
	expect(app.settings_note == "That is not a Region Digits backup." and Save.state_of(app.data, "0-0") == "done", "other text changes nothing")
	app.sheets.close()
	app.data = Save.fresh()
	app.rebuild()
	clip[0] = good
	app.restore_backup()
	expect(Save.state_of(app.data, "0-0") == "done" and app.data["at"] == "0-1", "restored")
	app.sheets.close()

	# Erasing in mid-gleam leaves the piece raw.
	app.instant = false
	app.open_panel("0-5")
	app.view.still = false
	b = app.bench
	var piece: Array = b.panel["pieces"].filter(func(q: Array) -> bool: return q.any(func(i: int) -> bool: return b.values[i] == 0))[0]
	app.instant = true
	for i in piece:
		if b.values[i] == 0:
			app.chosen = i
			app.on_digit(b.panel["solution"][i])
	await _settle(2)
	app.on_erase()
	await create_timer(1.0).timeout
	expect(app.view.shine[b.panel["regions"][piece[0]]] == 0.0, "a piece opened mid-gleam is raw again")
	# Another language in the middle of a panel: the same panel, undo included.
	app.on_notes()
	var depth: int = b._past.size()
	app.set_language("de")
	expect(app.bench == b and b._past.size() == depth and app.writing_notes, "a new language keeps undo and notes mode")
	app.set_language("")
	app.sheets.close()

	# A damaged file.
	app.queue_free()
	await _settle()
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{{{")
	f.close()
	app = await _start()
	expect(app.status_label.text.begins_with("The saved panels"), "a damaged save is told, and play goes on")
	app.set_still(true)
	expect(app.view.still and Save.load_from(PATH)["still"], "reduce motion is kept")
	app.queue_free()
	await _settle()
	_clean()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

