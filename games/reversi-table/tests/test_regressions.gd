extends SceneTree
## Faults found in review, kept fixed: the winner after a relaunch, one count per finished game,
## the reason for a double turn, a language change in the middle of things, a result that waits for
## an open sheet, records and backups through the real menu, and the review request's one place.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const BoardView = preload("res://scripts/board.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const GATE := "user://foundry_review_gate.json"

var checks := 0
var failures := 0
var asked := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		push_error("regressions watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _spawn() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


func _again_from_disk(scene: Node) -> Node:
	scene.queue_free()
	await _settle(2)
	var fresh := _spawn()
	await _settle(4)
	return fresh


func _wipe() -> void:
	for f in [Save.PATH, GATE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Display.clear_saved()


func _run() -> void:
	_wipe()
	var scene := _spawn()
	await _settle()

	# A finished game keeps its winner after a relaunch, and is counted once.
	scene.qa_mode("win")
	await _settle()
	expect(scene.records["0"]["played"] >= 1 and scene.finished >= 1, "a finished game is counted")
	var played: int = scene.records["0"]["played"]
	var line: String = scene.status_label.text
	expect(line.begins_with("You won"), "the status names the winner (%s)" % line)
	scene = await _again_from_disk(scene)
	expect(scene.over and scene.status_label.text == line, "after a relaunch the same winner is named (%s)" % scene.status_label.text)
	expect(scene.records["0"]["played"] == played, "a relaunch does not count the game again")
	expect(scene.new_btn.visible and not scene.new_btn.disabled, "a finished board offers a new game")

	# The app was closed between the last move and its count.
	scene.counted = false
	scene._persist()
	scene = await _again_from_disk(scene)
	expect(scene.records["0"]["played"] == played + 1 and scene.counted, "a game closed before its count is counted at the next launch")

	# Two moves in a row by the computer are explained, also after a relaunch.
	scene.qa_mode("again")
	await _settle()
	expect(scene.status_label.text == "You had no move, so Iris played 2 in a row.", "a double turn is explained (%s)" % scene.status_label.text)
	scene._persist()
	scene = await _again_from_disk(scene)
	expect(scene.status_label.text.begins_with("You had no move"), "and explained again after a relaunch")

	# A language change keeps the game, in every state it can happen in.
	for mode in ["mid", "hint", "again", "win", "two", "menu"]:
		scene.qa_mode(mode)
		await _settle()
		var before: Array = scene.board.duplicate()
		var moves: int = scene.history.size()
		scene.set_language("de")
		await _settle()
		expect(scene.board == before and scene.history.size() == moves, "%s: the game is the same after a language change" % mode)
		expect(scene.page.is_inside_tree() and scene.hint_btn.is_inside_tree(), "%s: the screen is built again" % mode)
		scene.set_language("en")
		await _settle()
	scene.qa_mode("mid")
	scene.qa_timed = true
	scene.again()
	scene.set_language("fr")
	await _settle()
	expect(not scene._again_on and scene.board_view.discs[0].is_inside_tree(), "a language change ends a replay cleanly")
	scene.qa_timed = false
	scene.set_language("en")
	# While the computer is thinking: its move still comes.
	scene.qa_reset(6)
	scene.tap_cell(int(R.legal_moves(scene.board, R.INK)[0]["cell"]))
	expect(scene.ai_wait, "the computer is thinking")
	scene.set_language("ja")
	await _settle(6)
	expect(scene.to_move == R.INK and scene.history.size() == 3, "the computer still answers after a language change")
	scene.set_language("en")

	# A result does not replace a sheet someone is reading.
	scene.qa_mode("win")
	scene.sheets.close_all()
	var last: Dictionary = scene.history[scene.history.size() - 2]
	scene._new_position()
	scene.board = last["board"]
	scene.to_move = int(last["side"])
	scene.history = [{"board": last["board"], "side": last["side"], "last": -1}]
	scene.open_help()
	if scene.to_move == R.BONE:
		scene._ai_reply()
	else:
		scene.tap_cell(int(R.legal_moves(scene.board, R.INK)[0]["cell"]))
	await _settle()
	expect(scene.over and scene.result_waiting and scene.sheet_layer.find_child("HelpClose", true, false) != null, "the help stays open when the game ends under it")
	scene.sheets.close_all()
	await _settle()
	expect(scene.sheet_layer.find_child("RecordLine", true, false) != null, "the result shows when the help closes")
	scene.new_game_confirmed()
	await _settle()
	expect(scene.sheet_layer.get_child_count() == 0 and scene.history.size() == 1, "Play again leaves no sheet on the new game")

	# Backup through the game: everything comes back, and foreign text changes nothing.
	scene.qa_mode("mid")
	var text: String = Save.backup(scene.state())
	var board_then: Array = scene.board.duplicate()
	var records_then: Dictionary = scene.records.duplicate(true)
	scene.qa_reset(2)
	scene.records = {}
	expect(not scene.adopt_backup("hello") and scene.records.is_empty(), "text that is no backup is refused")
	expect(scene.adopt_backup(text), "a backup is taken")
	await _settle()
	expect(scene.board == board_then and scene.records == records_then, "the backup brings back the game and the records")

	# The menu lists what was played, and Two players keeps its own count.
	scene.open_menu(false)
	await _settle()
	expect(scene.sheet_layer.find_child("RecordLines", true, false) != null, "the menu shows the finished games")
	scene.sheets.close_all()

	# Android's Back closes the sheet on top and must not end the app with it.
	expect(not quit_on_go_back, "the engine does not quit on Back by itself")
	scene.open_menu(false)
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheet_layer.get_child_count() == 0 and scene.is_inside_tree(), "Back closes the menu and stays in the game")

	# Larger text switched in the menu: the page fits as soon as the menu closes.
	for size in [Vector2i(375, 667), Vector2i(375, 600)]:
		root.size = size
		scene.qa_mode("mid")
		await _settle()
		scene.open_menu(false)
		await _settle()
		(scene.sheet_layer.find_child("DisplayLargeTextToggle", true, false) as BaseButton).button_pressed = true
		scene.sheets.close_all()
		await _settle()
		var width: float = scene.get_viewport().get_visible_rect().size.x
		for c in scene.page.find_children("*", "Control", true, false):
			if (c as Control).is_visible_in_tree():
				expect((c as Control).get_global_rect().end.x <= width + 1.0, "%d: %s stays on the screen after Larger text" % [size.y, c.name])
		expect(scene.scroll.size.x <= width + 1.0, "%d: the page is no wider than the screen" % size.y)
		Display.set_large_text(false)
		scene.render()

	# A hint's reason survives a language change and goes with the position it was for.
	scene.qa_mode("hint")
	expect(scene.why_text() != "", "a hint has a reason")
	scene.set_language("de")
	var german: String = scene.why_text()
	scene.set_language("en")
	expect(german != "" and german != scene.why_text(), "the reason is told in the new language")
	scene.undo()
	expect(scene.why_text() == "", "after Undo the old reason is gone")
	scene.hint()
	scene.tap_cell(scene.hint_cell)
	expect(scene.why_text() == "", "after the next move too")

	# Keys stay inside an open sheet.
	scene.qa_mode("mid")
	scene.open_menu(false)
	await _settle()
	expect(not scene.undo_btn.has_focus() and scene.sheet_layer.is_ancestor_of(root.gui_get_focus_owner()), "focus is inside the menu")
	scene.undo_btn.grab_focus()
	expect(not scene.undo_btn.has_focus(), "a button under the sheet cannot take focus")
	scene.sheets.close_all()

	# A backup carries sound and display settings too.
	Feedback.set_sound(false)
	Display.set_large_text(true)
	var full: String = Save.backup(scene.state())
	Feedback.set_sound(true)
	Display.set_large_text(false)
	expect(scene.adopt_backup(full) and not Feedback.sound_on and Display.large_text, "the backup brings back sound and text size")
	Feedback.set_sound(true)
	Display.set_large_text(false)

	# The review request: only after a finished game was read, after three games on three days.
	var Bridge := load("res://scripts/foundry/review_bridge.gd")
	scene.review = Bridge.new(GATE, func() -> void: asked += 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GATE))
	scene.review.load_state()
	var today: int = Bridge.local_day_ordinal()
	scene.review.record_completion(1, today - 2)
	scene.review.record_completion(2, today - 1)
	scene.qa_mode("mid")
	scene.at_rest()
	expect(asked == 0, "no request in the middle of a game")
	scene.qa_mode("win")
	await _settle()
	expect(asked == 0, "no request while the result is open")
	scene.sheets.close_all()
	expect(asked == 1, "one request when the third day's result is closed (%d)" % asked)
	scene.sheets.show_result("ink", 40, 24)
	scene.sheets.close_all()
	expect(asked == 1, "and never a second one")
	scene.queue_free()
	await _settle(2)
	_wipe()
	print("regressions checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
