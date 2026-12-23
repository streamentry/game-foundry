extends SceneTree
## The real scene: first move, computer reply, undo, hint, lanes, save and resume, two
## players, records, backup, look change, review and nudge wiring.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("scene test watchdog")
		quit(1))
	call_deferred("_run")


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:
		await process_frame
	return scene


func _close(scene: Node) -> void:
	scene.queue_free()
	await process_frame


func _run() -> void:
	_wipe()
	root.size = Vector2i(414, 896)
	var s: Node = await _open()
	await _first_moves(s)
	await _targets(s)
	await _undo(s)
	await _hints(s)
	await _gift(s)
	await _resume(s)
	s = await _open()
	await _whole_games(s)
	await _backup(s)
	await _sheets_keep_focus(s)
	await _close(s)
	await _bad_saves()
	_nudge_rules()
	_wipe()
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _first_moves(s: Node) -> void:
	expect(s.st["n"] == 5 and s.st["log"].is_empty() and s.my_turn(), "opens on an empty 5x5 with you to plant")
	expect(s.status.text == "Tap between two posts to plant a hedge.", "the coach starts with the first action")
	s.field.fences[0].pressed.emit()
	expect(s.st["log"].size() >= 2 and s.st["log"][0] == 0 and s.my_turn(), "your hedge, then the computer's, then you")
	expect(s.trail().size() == s.st["log"].size() - 1, "every computer hedge since your turn is marked")
	expect(s.status.text == "Close a fourth side to sow the field.", "the coach moves on")
	expect(not s.field.fences[0].visible, "a planted hedge is no longer a button")
	var before: int = s.st["log"].size()
	s.tap_edge(0)
	expect(s.st["log"].size() == before, "tapping a planted hedge does nothing")


## Each point of the board belongs to exactly one hedge, and targets keep 44 pt at 7x7.
func _targets(s: Node) -> void:
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		for n in R.SIZES:
			s.set_up({"n": n, "two": true})
			for i in 8:  # a resize settles over a few frames
				await process_frame
			var small := 0
			for f in s.field.fences:
				small += 1 if f.size.x < 44.0 or f.size.y < 44.0 else 0
			expect(small == 0, "%s %dx%d: every hedge target is at least 44 pt (%d small)" % [size, n, n, small])
			var rng := RandomNumberGenerator.new()
			rng.seed = n
			for i in 60:
				var p: Vector2 = s.field.origin + Vector2(rng.randf(), rng.randf()) * s.field.gap * n
				var hits: int = s.field.fences.filter(func(f: Control) -> bool: return f._has_point(p - f.position) and Rect2(Vector2.ZERO, f.size).has_point(p - f.position)).size()
				expect(hits >= 1 and hits <= 2, "a tap on the board always finds a hedge (%d)" % hits)
			var board := Rect2(s.field.origin, Vector2.ONE * s.field.gap * n)
			expect(board.position.y >= 0.0 and board.end.y <= s.field.size.y + 0.5, "%s %dx%d: the board fits its space" % [size, n, n])
			expect(s.page.get_combined_minimum_size().y <= s.scroll.size.y + 0.5, "%s %dx%d: no scrolling to play" % [size, n, n])
	root.size = Vector2i(414, 896)
	s.set_up({"n": 5, "two": false, "level": "gentle"})


func _undo(s: Node) -> void:
	s.data["first"] = 1
	s.new_game()
	expect(not s.can_undo() or 0 in s.st["by"], "nothing to undo before your first hedge")
	s.qa_play_moves(4)
	var log_before: Array = s.st["log"].duplicate()
	var mine: int = s.st["log"].size()
	s.qa_play_moves(1)
	var after: Array = s.st["log"].duplicate()
	s.undo()
	expect(s.st["log"] == log_before and s.st["log"].size() == mine, "undo returns to just before your last hedge")
	s.tap_edge(after[mine])
	expect(s.st["log"] == after, "the same hedge gets the same answer")
	while s.can_undo():
		s.undo()
	expect(not 0 in s.st["by"], "undo reaches the start")


func _hints(s: Node) -> void:
	s.new_game()
	var before: Dictionary = s.st.duplicate(true)
	s.hint()
	expect(s.hint_edge >= 0 and s.st == before and s.why_text != "", "a hint shows a hedge, explains it and plays nothing")
	expect(R.can_play(s.st, s.hint_edge), "the hinted hedge is open")
	s.toggle_lanes()
	expect(s.show_lanes and s.status.text == "No lanes yet.", "Lanes says when there is nothing to show")
	s.toggle_lanes()


func _gift(s: Node) -> void:
	s.qa_mode("gift")
	expect(s.gift.size() in [2, 4], "the sharp level leaves two, or four in a ring (%s)" % [s.gift])
	expect(s.status.text.begins_with("Maud left you %d on purpose" % s.gift.size()), "and the game says so: %s" % s.status.text)
	expect(s.why_text.contains("chose not to close"), "and explains it")
	for b in s.gift:
		expect(s.st["boxes"][b] == 0, "a marked field is still open")
	s.qa_play_moves(1)
	expect(s.gift.is_empty() or s.status.text.contains("on purpose"), "marks clear when you plant")


func _resume(s: Node) -> void:
	s.qa_mode("mid")
	var st: Dictionary = s.st.duplicate(true)
	await _close(s)
	var again: Node = await _open()
	expect(again.st == st, "a restart resumes the same board")
	# Killed while the computer was planting: it carries on instead of losing its turn.
	var data: Dictionary = again.data.duplicate(true)
	await _close(again)
	data["log"] = [0]
	data["first"] = 0
	data["two"] = false
	Save.write(data)
	again = await _open()
	expect(again.my_turn() and again.st["log"].size() > 1, "a save from the computer's turn continues")
	await _close(again)


func _whole_games(s: Node) -> void:
	s.data["records"] = {}
	var finished: int = s.data["finished"]
	for mode in ["win", "lose"]:
		s.data["records"] = {}
		s.qa_mode(mode)
		await process_frame
		var level := "gentle" if mode == "win" else "sharp"
		var r: Dictionary = s.data["records"][level]
		expect(R.is_over(s.st) and r["played"] >= 1 and r["won"] <= r["played"], "%s is recorded %s" % [mode, r])
		expect(r["won"] >= 1 if mode == "win" else r["played"] > r["won"], "%s counts the right way" % mode)
		var sheet: Node = s.sheet_layer.find_child("ResultSheet", true, false)
		expect(sheet != null, "%s shows the result" % mode)
		var played: int = r["played"]
		s._resume()
		expect(s.data["records"][level]["played"] == played, "a finished game is counted once")
		expect(not s.can_undo(), "a finished game cannot be undone")
	expect(s.data["finished"] > finished, "finished games are counted for the review request")
	expect(not s.review.maybe_request_review(1, true), "no review request without the native plugin and three days")
	s.sheets.close_and_return()
	var recs: Dictionary = s.data["records"].duplicate(true)
	s.qa_mode("two")
	while not R.is_over(s.st):
		s.qa_play_moves(1)
	await process_frame
	expect(s.data["records"] == recs, "two-player games keep no record")
	expect(s.status.text in ["Wheat wins.", "Flax wins.", "A tie."], "two-player results name the crop: %s" % s.status.text)


func _backup(s: Node) -> void:
	s.qa_mode("mid")
	s.persist()
	var text := Save.backup(s.data)
	var log_was: Array = s.st["log"].duplicate()
	expect(text.contains("\n") and text.contains("\"game\": \"Long Acre\""), "the backup is readable text")
	s.new_game()
	expect(not s.adopt_backup("hello") and not s.adopt_backup("{\"game\":\"Other\",\"version\":1,\"state\":{}}"), "other text is refused")
	expect(s.st["log"] != log_was, "a refused backup changes nothing")
	expect(s.adopt_backup(text) and s.st["log"] == log_was, "a backup brings the game back")
	for look in ["dusk", "day"]:
		s.sheets._set_look(look)
		await process_frame
		expect(s.st["log"] == log_was and s.data["look"] == look, "changing the look keeps the game")
	s.sheets.close_and_return()


func _sheets_keep_focus(s: Node) -> void:
	for opener in ["open_menu", "open_help", "open_languages"]:
		s.sheets.call(opener)
		for i in 3:
			await process_frame
		var f: Control = root.gui_get_focus_owner()
		expect(f != null and s.sheet_layer.is_ancestor_of(f), "%s focuses a control in the sheet" % opener)
		for i in 60:
			var nx := f.find_next_valid_focus()
			if nx == null:
				break
			f = nx
			expect(s.sheet_layer.is_ancestor_of(f), "%s: Tab stays in the sheet" % opener)
		s.sheets.close_and_return()
		await process_frame
		expect(root.gui_get_focus_owner() in [s.menu_btn, s.help_btn], "%s: closing gives focus back" % opener)
	s.sheets.open_menu()
	expect(s.sheet_layer.find_children("ReduceMotionToggle", "", true, false).size() == 1, "one Reduce motion switch")
	expect(s.sheet_layer.find_child("NudgeToggle", true, false) == null, "no reminder switch while nothing can be sent")
	s.sheets.close_and_return()


func _bad_saves() -> void:
	for text in ["", "not json", "[]", "{\"version\":1}", "{\"version\":9,\"state\":{}}",
			"{\"version\":1,\"state\":{\"n\":99,\"log\":[1,1],\"level\":5,\"first\":\"x\",\"coach\":-4,\"records\":{\"sharp\":{\"played\":2,\"won\":9}}}}",
			"{\"version\":1,\"state\":{\"n\":5,\"first\":0,\"log\":[3,3],\"two\":\"yes\"}}"]:
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var s: Node = await _open()
		expect(s.st["n"] == 5 and s.my_turn() and s.st["log"].is_empty(), "a damaged save opens a fresh game: %s" % text.left(30))
		await _close(s)


## 30 simulated days: caps, quiet hours, no line twice in a month, nothing without consent.
func _nudge_rules() -> void:
	for bank in [Nudges.OPEN_GATE, Nudges.CLOSE_CALL]:
		var errs: Array = Scheduler.validate_bank(bank)
		expect(errs.is_empty(), "the lines pass the bank rules: %s" % [errs])
	var st := R.replay(5, 0, [0, 7, 9])
	var n := Nudges.new()
	expect(not n.offer(st, false, "Bram", 1)["scheduled"], "nothing without consent")
	n.scheduler.set_consent(true)
	n.scheduler.set_in_session(true)
	expect(n.offer(st, false, "Bram", 1)["reason"] == "in_session", "nothing while playing")
	n.scheduler.set_in_session(false)
	expect(not n.offer(R.new_game(5, 0), false, "Bram", 1)["scheduled"], "an untouched board earns nothing")
	expect(not n.offer(st, true, "Bram", 1)["scheduled"], "two-player games earn nothing")
	var seen := {}
	var days: Array = []
	for day in range(100, 130):
		for again in 2:
			var got: Dictionary = n.offer(st, false, "Bram", day)
			if got["scheduled"]:
				expect(not seen.has(got["text"]), "no line repeats within the month")
				expect(not n.scheduler.is_quiet_hour(got["hour"]), "quiet hours hold")
				expect(not got["text"].contains("{"), "the line is complete")
				seen[got["text"]] = true
				days.append(day)
	for d in days:
		expect(days.count(d) == 1, "at most one a day")
		expect(days.filter(func(x: int) -> bool: return x <= d and d - x < 7).size() <= 3, "at most three a week")
	n.scheduler.record_ignored()
	n.scheduler.record_ignored()
	expect(n.offer(st, false, "Bram", 200)["reason"] == "paused_after_ignores", "two ignored nudges pause them")
