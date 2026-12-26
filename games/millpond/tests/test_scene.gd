extends SceneTree
## The real scene: first move, every tap answered, takes, moves, undo, hint, replay, save
## and resume in every phase, whole games, the tally, restart confirmation, backup, the
## thinking thread, review and nudge wiring.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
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
	create_timer(240.0).timeout.connect(func() -> void:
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
	_every_tap_answers(s)
	_takes(s)
	_moves(s)
	_undo(s)
	_hints(s)
	_replay(s)
	await _resume(s)
	s = await _open()
	await _whole_games(s)
	await _restart_asks(s)
	await _backup(s)
	await _sheets_keep_focus(s)
	await _thread(s)
	await _close(s)
	await _bad_saves()
	_nudge_rules()
	_wipe()
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _first_moves(s: Node) -> void:
	expect(s.st["log"].is_empty() and s.my_turn() and s.st["hand"] == [9, 9], "opens on an empty slate with you to place")
	expect(s.status.text == "Tap a ringed point to place a stone.", "the coach starts with the first action")
	expect(s.board.marks["place"].size() == 24, "every empty point is marked as legal before the first tap")
	expect(s.again_btn.disabled and s.undo_btn.disabled, "nothing to undo or replay yet")
	s.board.points[0].pressed.emit()
	expect(s.st["log"].size() == 2 and s.st["log"][0] == R.place_code(0) and s.my_turn(), "your stone, then the computer's, then you")
	expect(s.trail()["side"] == 1 and s.trail()["steps"] == [s.st["log"][1]], "the computer's turn stays marked")
	expect(not s.again_btn.disabled, "and can be shown again")
	expect(s.status.text != "Tap a ringed point to place a stone.", "the coach moves on")
	var before: int = s.st["log"].size()
	s.tap_point(0)
	expect(s.st["log"].size() == before and s.status.text == "Taken. Place on a ringed point.", "a tap on a stone says why nothing happened")
	expect(s.plaques[0].phase_label.text == "8 to place" and s.plaques[1].phase_label.text == "8 to place", "each side shows its phase")
	expect(s.board.points[0].accessibility_name == "outer ring, top left, your pale stone", "points are named for screen readers: %s" % s.board.points[0].accessibility_name)
	expect(s.board.points[17].accessibility_name.begins_with("inner ring, top, "), "by ring and place: %s" % s.board.points[17].accessibility_name)
	var empty: int = s.st["board"].find(0)
	expect(s.board.points[empty].accessibility_name.ends_with("empty, you may place here"), "and say what is legal: %s" % s.board.points[empty].accessibility_name)


## Targets of 44 pt that never overlap, a slate that fits, and no scrolling to play.
func _targets(s: Node) -> void:
	for size in [Vector2i(375, 667), Vector2i(414, 896), Vector2i(320, 568)]:
		root.size = size
		for i in 8:  # a resize settles over a few frames
			await process_frame
		var small := 0
		var overlap := 0
		var outside := 0
		var screen := Rect2(Vector2.ZERO, s.get_viewport().get_visible_rect().size)
		for a in s.board.points:
			small += 1 if a.size.x < 43.9 or a.size.y < 43.9 else 0
			outside += 0 if screen.encloses(a.get_global_rect()) else 1
			expect(a.get_global_rect().get_center().distance_to(s.board.get_global_rect().position + s.board.at(a.point)) < 1.0, "the target is centred on its point")
			for b in s.board.points:
				if a != b and a.get_global_rect().grow(-0.5).intersects(b.get_global_rect().grow(-0.5)):
					overlap += 1
		if size.x >= 375:
			expect(small == 0, "%s: every point target is at least 44 pt (%d small)" % [size, small])
			expect(s.page.get_combined_minimum_size().y <= s.scroll.size.y + 0.5, "%s: no scrolling to play" % size)
		expect(overlap == 0, "%s: targets do not overlap (%d)" % [size, overlap])
		expect(outside == 0, "%s: every target is on the screen (%d outside)" % [size, outside])
	root.size = Vector2i(414, 896)
	for i in 6:
		await process_frame


func _restore(s: Node, st: Dictionary) -> void:
	s.st = st.duplicate(true)
	s.sel = -1
	s.warn = ""
	s.took_note = false
	s.busy = ""
	s.hint_steps = []
	s.sheets.close_sheets()
	s.render()


## The promise in DESIGN.md: no tap on the board does nothing without saying why.
func _every_tap_answers(s: Node) -> void:
	var silent := 0
	var tried := 0
	for mode in ["launch", "place", "mill", "move", "select", "fly", "two", "win"]:
		s.qa_mode(mode)
		s.instant = true
		var st: Dictionary = s.st.duplicate(true)
		var two: bool = s.data["two"]
		var picked: int = s.sel
		for p in R.N:
			_restore(s, st)
			s.data["two"] = two
			s.sel = picked
			s.render()
			var log_before: int = s.st["log"].size()
			s.tap_point(p)
			tried += 1
			var acted: bool = s.st["log"].size() != log_before or s.sel != picked or s.sheet_layer.get_child_count() > 0
			if not acted and s.warn == "":
				silent += 1
				push_error("silent tap: %s point %d" % [mode, p])
			if s.warn != "":
				expect(s.status.text == s.warn, "the reason is on the status line")
		# While the computer plays, a tap is answered too.
		_restore(s, st)
		if not R.is_over(st):
			s.busy = "think"
			s.tap_point(0)
			expect(s.warn.begins_with("Wait"), "%s: a tap during the computer's turn says to wait" % mode)
			s.busy = ""
		_restore(s, st)
	expect(silent == 0, "%d of %d taps did nothing without a reason" % [silent, tried])
	s.data["two"] = false


func _takes(s: Node) -> void:
	s.qa_mode("mill")
	s.instant = true
	expect(s.st["taking"] and s.st["turn"] == 0, "you have closed a mill")
	expect(s.status.text == "Mill! Take a stone with a dashed ring.", "the status says what to do: %s" % s.status.text)
	var safe: Array = R.shielded(s.st)
	var free: Array = R.can_take(s.st)
	expect(not safe.is_empty() and s.board.marks["shield"] == safe and s.board.marks["take"] == free, "takeable and shielded stones are both marked")
	var before: int = s.st["log"].size()
	s.tap_point(safe[0])
	expect(s.st["log"].size() == before and s.status.text == "Safe in a mill. Take a stone with a dashed ring.", "a shielded stone explains itself: %s" % s.status.text)
	expect(s.board.points[safe[0]].accessibility_name.contains("safe in a mill") and s.board.points[free[0]].accessibility_name.contains("may be taken"), "screen readers hear both")
	expect(s.undo_btn.disabled == false and s.hint_btn.disabled == false, "undo and hint work while taking")
	s.hint()
	expect(R.kind(s.hint_steps[0]) == "take" and R.to(s.hint_steps[0]) in free and s.why_text != "", "a hint while taking names a stone to take")
	var theirs: int = R.total(s.st, 1)
	s.tap_point(free[0])
	expect(R.total(s.st, 1) == theirs - 1, "the stone is taken")
	expect(s.my_turn() or R.is_over(s.st), "and after the reply it is your turn again")


func _moves(s: Node) -> void:
	s.qa_mode("move")
	s.instant = true
	expect(R.phase(s.st, 0) == "move" and s.plaques[0].phase_label.text == "Moving", "the moving phase is shown")
	var from: int = R.sources(s.st)[0]
	expect(s.board.marks["movable"] == R.sources(s.st) and s.board.marks["targets"].is_empty(), "stones that can move are marked before any tap")
	s.tap_point(from)
	expect(s.sel == from and s.board.marks["targets"] == R.targets(s.st, from), "a picked stone shows where it may go")
	s.tap_point(from)
	expect(s.sel == -1, "a second tap puts it down")
	s.tap_point(from)
	var far := -1
	for p in R.N:
		if s.st["board"][p] == 0 and not p in R.targets(s.st, from):
			far = p
	if far >= 0:
		s.tap_point(far)
		expect(s.status.text == "Too far. A stone moves one step along a line." and s.sel == from, "a far point explains itself and keeps the stone picked")
	var before: int = s.st["log"].size()
	var goal: int = R.targets(s.st, from)[0]
	s.tap_point(goal)
	expect(s.st["log"].size() > before and s.st["log"][before] == R.move_code(from, goal), "the stone moves")
	s.qa_mode("fly")
	s.instant = true
	expect(R.phase(s.st, 0) == "fly" and s.plaques[0].phase_label.text == "Flying", "the flying phase is shown")
	var flyer: int = R.sources(s.st)[0]
	s.tap_point(flyer)
	expect(s.board.marks["targets"].size() == s.st["board"].count(0), "a flying stone may go to every empty point")


func _undo(s: Node) -> void:
	s.qa_reset(11)
	s.data["first"] = 1
	s.st = R.new_game(1, true)
	s._start_computer()
	expect(not s.can_undo() and s.st["by"] == [1], "nothing to undo before your first stone, even when the computer began")
	s.qa_play(6)
	var log_before: Array = s.st["log"].duplicate()
	s.qa_play(1)
	var after: Array = s.st["log"].duplicate()
	s.undo()
	expect(s.st["log"] == log_before, "undo returns to just before your last turn, taking back the reply")
	s.qa_play(1)
	expect(s.st["log"] == after, "the same step gets the same answer")
	# Across a take: your mill step, your take and the reply all go back together.
	s.qa_mode("mill")
	s.instant = true
	var mill_log: Array = s.st["log"].duplicate()
	var at: int = R.last_turn_start(s.st, 0)
	var theirs: int = R.total(s.st, 1)
	s.tap_point(R.can_take(s.st)[0])
	expect(s.st["log"].size() > mill_log.size(), "the take and the reply are played")
	if not R.is_over(s.st):
		s.undo()
		expect(s.st["log"] == mill_log.slice(0, at) and not s.st["taking"] and s.my_turn(), "undo across a take goes back before the mill was closed")
		expect(R.total(s.st, 1) == theirs, "and the taken stone is back")
	s.qa_mode("mill")
	s.instant = true
	s.undo()
	expect(not s.st["taking"] and s.my_turn() and s.st["log"].size() == at, "undo in the middle of a take takes the mill step back")
	while s.can_undo():
		s.undo()
	expect(not 0 in s.st["by"], "undo reaches your first stone")
	# Two players: one step at a time.
	s.qa_mode("two")
	s.instant = true
	var n: int = s.st["log"].size()
	s.undo()
	expect(s.st["log"].size() == n - 1, "with two players undo takes back one step")
	s.data["two"] = false


func _hints(s: Node) -> void:
	for mode in ["place", "move", "fly"]:
		s.qa_mode(mode)
		s.instant = true
		var before: Dictionary = s.st.duplicate(true)
		s.hint()
		expect(not s.hint_steps.is_empty() and s.st == before and s.why_text != "", "%s: a hint shows a step, explains it and plays nothing" % mode)
		expect(R.is_legal(s.st, s.hint_steps[0]), "%s: the hinted step is legal" % mode)
		expect(s.status.text == "Try the dashed orange mark. Tap ? for why.", "%s: the status points at it" % mode)
		var code: int = s.hint_steps[0]
		if R.kind(code) == "move":
			s.tap_point(R.from(code))
		s.tap_point(R.to(code))
		expect(s.hint_steps.is_empty() and s.why_text == "", "%s: the hint clears when you play" % mode)


func _replay(s: Node) -> void:
	s.qa_mode("trail")
	s.instant = true
	var before: Dictionary = s.st.duplicate(true)
	expect(s.trail()["steps"].size() == 2 and R.kind(s.trail()["steps"][1]) == "take", "a mill and its take are both kept as the last turn")
	expect(s.status.text.ends_with("closed a mill and took a stone."), "and named: %s" % s.status.text)
	expect(s.status.accessibility_description.contains("took the stone on"), "and described for screen readers")
	s.show_again()
	expect(s.st == before and s.busy == "", "showing the turn again changes nothing")


func _resume(s: Node) -> void:
	for mode in ["place", "mill", "move", "fly", "trail"]:
		s.qa_mode(mode)
		s.persist()
		var st: Dictionary = s.st.duplicate(true)
		await _close(s)
		s = await _open()
		expect(s.st == st, "%s: a restart resumes the same game" % mode)
		expect(s.st["taking"] == (mode == "mill"), "%s: a mill waiting for its take is kept" % mode)
		if mode == "mill":
			expect(s.board.marks["take"] == R.can_take(s.st) and s.status.text.begins_with("Mill!"), "and the take is asked for again")
	# Killed while the computer was thinking: it carries on instead of losing its turn.
	var data: Dictionary = s.data.duplicate(true)
	await _close(s)
	data["log"] = [R.place_code(0)]
	data["first"] = 0
	data["two"] = false
	data["counted"] = false
	Save.write(data)
	s = await _open()
	expect(s.my_turn() and s.st["log"].size() == 2, "a save from the computer's turn continues")
	await _close(s)
	# Killed between the computer's mill and its take: it takes.
	data["first"] = 1
	data["level"] = "steady"
	data["log"] = [R.place_code(8), R.place_code(0), R.place_code(9), R.place_code(20), R.place_code(10)]
	Save.write(data)
	s = await _open()
	expect(s.my_turn() and s.st["log"].size() == 6 and R.kind(s.st["log"][5]) == "take" and s.st["by"][5] == 1, "a save from the middle of the computer's take continues with the take")
	await _close(s)
	Save.write(Save.defaults())


func _whole_games(s: Node) -> void:
	var finished: int = s.data["finished"]
	for mode in ["win", "lose"]:
		s.data["records"] = {}
		s.qa_mode(mode)
		await process_frame
		await process_frame
		var level := "gentle" if mode == "win" else "sharp"
		var r: Dictionary = s.data["records"].get(level, {})
		expect(R.is_over(s.st) and r.get("played", 0) == 1, "%s is recorded %s" % [mode, r])
		expect(r.get("won", -1) == (1 if mode == "win" else 0), "%s counts the right way" % mode)
		var sheet: Node = s.sheet_layer.find_child("ResultSheet", true, false)
		expect(sheet != null, "%s shows the result" % mode)
		if sheet != null:
			expect((sheet.find_child("ReasonLine", true, false) as Label).text != "", "%s: the result says why the game ended" % mode)
		s._resume()
		expect(s.data["records"][level]["played"] == 1, "a finished game is counted once")
		expect(not s.can_undo(), "a finished game cannot be undone")
		expect(s.status.text == ("You win." if mode == "win" else "Gerda wins."), "%s: the status names the winner: %s" % [mode, s.status.text])
		s.sheets.close_sheets()
		s.tap_point(3)
		expect(s.sheet_layer.find_child("ResultSheet", true, false) != null, "a tap on a finished board shows the result again")
	expect(s.data["finished"] >= finished + 2, "finished games are counted")
	expect(not s.review.maybe_request_review(1, true), "no review request without the native plugin and three days")
	s.sheets.close_and_return()
	# A draw is recorded as a draw.
	var board: Array = []
	board.resize(R.N)
	board.fill(0)
	for p in [0, 2, 4, 20]:
		board[p] = 1
	for p in [8, 10, 12, 22]:
		board[p] = 2
	s.data["level"] = "gentle"
	s.data["two"] = false
	s.data["records"] = {}
	s.data["counted"] = false
	s.sheets.close_sheets()
	s.st = R.position(board, 0, [0, 0], true)
	s.st["quiet"] = R.QUIET_LIMIT - 1
	s.busy = ""
	s.instant = true
	s.render()
	s.tap_point(20)
	s.tap_point(21)
	await process_frame
	expect(R.is_over(s.st) and R.winner(s.st) == -1, "the hundredth quiet move ends the game")
	expect(s.data["records"].get("gentle") == {"played": 1, "won": 0, "drawn": 1}, "a draw is recorded as a draw: %s" % s.data["records"])
	expect(s.status.text == "A draw." and s.reason_text() == "100 moves went by without a mill.", "and named, with its reason: %s" % s.reason_text())
	s.sheets.close_sheets()
	# Two players: the tally counts the game, no record against a level.
	var recs: Dictionary = s.data["records"].duplicate(true)
	var two_before: int = s.data["two_played"]
	s.qa_mode("two")
	s.instant = true
	var guard := 0
	while not R.is_over(s.st) and guard < 600:
		s.qa_play(1)
		guard += 1
	await process_frame
	expect(R.is_over(s.st) and s.data["records"] == recs and s.data["two_played"] == two_before + 1, "two-player games are counted apart")
	expect(s.status.text in ["Pale wins.", "Dark wins.", "A draw."], "two-player results name the stones: %s" % s.status.text)
	s.sheets.close_sheets()
	s.sheets.open_menu()
	var lines := s.sheet_layer.find_child("RecordLines", true, false) as Label
	expect(lines != null and lines.text.contains("Two-player games finished: %d." % s.data["two_played"]) and lines.text.contains("Against Lotte: won 0 of 1, drawn 1."), "the menu shows the tally")
	s.sheets.close_and_return()
	s.data["two"] = false


func _restart_asks(s: Node) -> void:
	s.qa_mode("place")
	s.instant = true
	var log_was: Array = s.st["log"].duplicate()
	s.sheets.open_menu()
	(s.sheet_layer.find_child("NewGame", true, false) as Button).pressed.emit()
	expect(s.sheet_layer.find_child("RestartSheet", true, false) != null and s.st["log"] == log_was, "New game asks before ending a game in play")
	(s.sheet_layer.find_child("RestartNo", true, false) as Button).pressed.emit()
	expect(s.st["log"] == log_was and s.sheet_layer.find_child("MenuSheet", true, false) != null, "Keep playing keeps the game")
	(s.sheet_layer.find_child("Level_sharp", true, false) as Button).pressed.emit()
	expect(s.data["level"] == "steady" and s.st["log"] == log_was, "changing the opponent asks too")
	(s.sheet_layer.find_child("RestartYes", true, false) as Button).pressed.emit()
	expect(s.data["level"] == "sharp" and s.st["log"].size() <= 1 and s.sheet_layer.get_child_count() == 0, "and then starts the new game")
	expect(s.st["first"] == 1, "the side that starts alternates")
	# Before your first stone nothing is lost, so nothing is asked.
	s.sheets.open_menu()
	var fly_switch := s.sheet_layer.find_child("FlyToggle", true, false) as CheckButton
	fly_switch.grab_focus()
	fly_switch.button_pressed = false
	expect(not s.data["fly"] and not s.st["fly"] and s.sheet_layer.find_child("MenuSheet", true, false) != null, "switching flying off starts a game without it and keeps the menu open")
	expect(root.gui_get_focus_owner() == s.sheet_layer.find_child("FlyToggle", true, false), "and focus stays on the switch")
	s.sheets.open_help()
	await process_frame
	var said := false
	for l in s.sheets.help_sheet().find_children("*", "Label", true, false):
		said = said or (l as Label).text == "Flying is switched off in the menu."
	expect(said, "and help says so")
	s.sheets.close_and_return()
	s.set_up({"fly": true, "level": "steady"})
	await process_frame


func _backup(s: Node) -> void:
	s.qa_mode("move")
	s.persist()
	var text := Save.backup(s.data)
	var log_was: Array = s.st["log"].duplicate()
	expect(text.contains("\n") and text.contains("\"game\": \"Millpond\""), "the backup is readable text")
	s.set_up({}, true)
	expect(not s.adopt_backup("hello") and not s.adopt_backup("{\"game\":\"Other\",\"version\":1,\"state\":{}}"), "other text is refused")
	expect(s.st["log"] != log_was, "a refused backup changes nothing")
	expect(s.adopt_backup(text) and s.st["log"] == log_was, "a backup brings the game back")
	for look in ["night", "morning"]:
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


## The real path: the search runs on its own thread and the screen keeps drawing.
func _thread(s: Node) -> void:
	s.data["level"] = "sharp"
	s.set_up({}, true)
	s.data["first"] = 0
	s.st = R.new_game(0, true)
	s._new_epoch()
	s.instant = false
	s.render()
	s.tap_point(5)
	expect(s.busy == "think" and s.thinker != null, "the sharp level thinks on a thread")
	var frames := 0
	var slowest := 0
	var last := Time.get_ticks_msec()
	while s.busy != "" and frames < 4000:
		await process_frame
		frames += 1
		slowest = maxi(slowest, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
	expect(s.my_turn() and s.st["log"].size() == 2, "and answers (%d frames)" % frames)
	expect(frames >= 10, "the screen kept drawing while it thought (%d frames, slowest %d ms)" % [frames, slowest])
	print("thread: %d frames while thinking and showing, slowest %d ms" % [frames, slowest])
	# Replacing the game while it thinks drops the answer and leaves no thread behind.
	s.tap_point(6)
	expect(s.busy == "think", "thinking again")
	var steps: int = s.st["log"].size()
	s.undo()
	expect(s.busy == "think" and s.st["log"].size() == steps, "undo waits while the computer thinks")
	s.set_up({"level": "gentle"}, true)
	expect(s.thinker == null or s.busy == "think", "a new game stops the old search")
	for i in 90:
		await process_frame
	while s.busy != "":
		await process_frame
	expect(s.st["log"].size() <= 1 and s.my_turn(), "and the dropped answer is never played (%d steps)" % s.st["log"].size())
	s.instant = true


func _bad_saves() -> void:
	for text in ["", "not json", "[]", "{\"version\":1}", "{\"version\":9,\"state\":{}}",
			"{\"version\":1,\"state\":{\"log\":[1,1],\"level\":5,\"first\":\"x\",\"coach\":-4,\"fly\":\"no\",\"records\":{\"sharp\":{\"played\":2,\"won\":9}}}}",
			"{\"version\":1,\"state\":{\"first\":0,\"log\":[1000],\"two\":\"yes\"}}",
			"{\"version\":1,\"state\":{\"first\":0,\"log\":[0,8,1,12,2,5]}}"]:
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var s: Node = await _open()
		expect(s.my_turn() and s.st["log"].is_empty() and s.st["fly"], "a damaged save opens a fresh game: %s" % text.left(40))
		await _close(s)
	var clean := Save.clean({"records": {"sharp": {"played": 2, "won": 9, "drawn": 5}}, "log": "x"})
	expect(clean["records"]["sharp"] == {"played": 2, "won": 0, "drawn": 0} and clean["log"].is_empty(), "impossible records are thrown out: %s" % clean["records"])


## 30 simulated days: caps, quiet hours, no line twice in a month, nothing without consent.
func _nudge_rules() -> void:
	for bank in [Nudges.OPEN_SLATE, Nudges.CLOSE_CALL]:
		var errs: Array = Scheduler.validate_bank(bank)
		expect(errs.is_empty(), "the lines pass the bank rules: %s" % [errs])
	var st := R.replay(0, true, [0, 8, 2])
	var n := Nudges.new()
	expect(not Nudges.available(), "this build cannot send a reminder at all")
	expect(not n.offer(st, false, "Emil", 1)["scheduled"], "nothing without consent")
	n.scheduler.set_consent(true)
	n.scheduler.set_in_session(true)
	expect(n.offer(st, false, "Emil", 1)["reason"] == "in_session", "nothing while playing")
	n.scheduler.set_in_session(false)
	expect(not n.offer(R.new_game(0, true), false, "Emil", 1)["scheduled"], "an untouched slate earns nothing")
	expect(not n.offer(st, true, "Emil", 1)["scheduled"], "two-player games earn nothing")
	var seen := {}
	var days: Array = []
	for day in range(100, 130):
		for again in 2:
			var got: Dictionary = n.offer(st, false, "Emil", day)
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
	expect(n.offer(st, false, "Emil", 200)["reason"] == "paused_after_ignores", "two ignored nudges pause them")
