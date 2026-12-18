extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Hold to flag: holding a hidden square flags it in Reveal mode and digs it in Flag mode; the
## release that ends a hold does not also tap; a short press still taps; a press released early or
## dragged off resets cleanly; holds are refused before the first dig, ignored on a finished board
## and while a sheet is open; a hold is undoable; the hold ring grows and clears; help explains it.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("hold watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _press(c: Button, seconds: float) -> void:
	c.button_down.emit()
	var t := 0.0
	while t < seconds:
		c.advance_hold(0.05)
		t += 0.05
	c.button_up.emit()
	c.pressed.emit()


func _hidden(scene: Node) -> int:
	# A covered square whose contents the test does not care about, away from the opened area.
	var mines: Array = scene.st["mines"]
	for i in R.size(scene.st):
		if int(scene.st["cells"][i]) == R.HIDDEN and not mines.has(i):
			return i
	return -1


func _mine(scene: Node) -> int:
	for m in scene.st["mines"]:
		if int(scene.st["cells"][m]) == R.HIDDEN:
			return int(m)
	return -1


func _run() -> void:
	for p in ["user://mine_sweep_v1.json", "user://mine_sweep_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	root.size = Vector2i(375, 667)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)
	scene.qa_reset(4242, 0)
	await _settle()
	var first: int = scene.qa_first_cell()
	var c0: Button = scene.board.cell(first)
	expect(c0.has_signal("held") and c0.has_signal("tapped"), "squares expose tapped and held")

	# Before the first dig a hold is refused with a reason and changes nothing.
	var k0 := R.key(scene.st)
	await _press(c0, 0.6)
	expect(R.key(scene.st) == k0 and scene.note != "", "a hold before the first dig changes nothing and says why")
	expect(scene.st["phase"] == "ready", "the release ending that hold did not dig")

	# A short press digs, as before.
	await _press(c0, 0.1)
	expect(scene.st["phase"] == "play", "a short press digs the first square")
	expect(c0.hold_progress() == 0.0, "no hold ring after a release")

	# Reveal mode: hold flags a mine, the release does not dig it.
	var m := _mine(scene)
	expect(m >= 0, "a covered mine exists")
	var cm: Button = scene.board.cell(m)
	var before_undo: int = scene.undo_stack.size()
	cm.button_down.emit()
	cm.advance_hold(0.2)
	expect(cm.hold_progress() > 0.3 and cm.hold_progress() < 1.0, "the hold ring is part-way after 0.2 s")
	cm.advance_hold(0.3)
	expect(int(scene.st["cells"][m]) == R.FLAG, "holding a square in Reveal mode flags it")
	cm.button_up.emit()
	cm.pressed.emit()
	expect(int(scene.st["cells"][m]) == R.FLAG and scene.st["phase"] == "play", "the release after a hold does not dig the flagged mine")
	expect(scene.undo_stack.size() == before_undo + 1, "a hold flag is one undo step")
	expect(not scene.flag_mode, "a hold does not switch the mode")

	# Holding the flag again lifts it; undo puts it back.
	await _press(cm, 0.5)
	expect(int(scene.st["cells"][m]) == R.HIDDEN, "holding a flag lifts it")
	scene.undo()
	expect(int(scene.st["cells"][m]) == R.FLAG, "undo restores the flag")

	# A press released early taps, and a press dragged off (button_up, no pressed) leaves no hold behind.
	var h := _hidden(scene)
	var ch: Button = scene.board.cell(h)
	ch.button_down.emit()
	ch.advance_hold(0.2)
	ch.button_up.emit()
	expect(ch.hold_progress() == 0.0 and int(scene.st["cells"][h]) == R.HIDDEN, "a press dragged off does nothing")
	ch.advance_hold(0.5)
	expect(int(scene.st["cells"][h]) == R.HIDDEN, "time after a release does not flag")

	# Flag mode: hold digs, tap flags.
	scene.set_flag_mode(true)
	await _press(ch, 0.6)
	expect(int(scene.st["cells"][h]) != R.HIDDEN and int(scene.st["cells"][h]) != R.FLAG, "holding in Flag mode digs a safe square")
	var m2 := _mine(scene)
	if m2 >= 0:
		await _press(scene.board.cell(m2), 0.1)
		expect(int(scene.st["cells"][m2]) == R.FLAG, "a tap in Flag mode still flags")
	scene.set_flag_mode(false)

	# A sheet is open: holds do nothing.
	var m3 := _mine(scene)
	if m3 >= 0:
		scene.sheets.open_help()
		await _settle()
		var k1 := R.key(scene.st)
		scene.hold_cell(m3)
		expect(R.key(scene.st) == k1, "a hold does nothing while a sheet is open")
		scene.sheets.close_sheets()
		await _settle()

	# Finished board: holds are ignored.
	scene.qa_play_moves(300)
	await _settle()
	if R.over(scene.st):
		var k2 := R.key(scene.st)
		for i in R.size(scene.st):
			scene.hold_cell(i)
		expect(R.key(scene.st) == k2, "holds change nothing on a finished board")

	# Help explains the hold.
	scene.sheets.open_help()
	await _settle()
	var words := ""
	for n in scene.sheets.help_root.find_children("*", "Label", true, false):
		words += (n as Label).text + " "
	expect(words.contains("Hold a square to flag"), "help step explains holding to flag")
	expect(words.contains("hold to flag"), "the key explains holding a hidden square")

	print("test_hold_flag: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
