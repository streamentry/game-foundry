extends SceneTree
## Mill problems at their edges: what an independent review broke on 2026-12-26, each kept as a
## test. Real playback (instant = false), rebuilds in the middle of it, game-ending wrong steps,
## focus, help with flying off, results that wait, and hand-edited saves.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Problems = preload("res://scripts/problems.gd")
const Display = preload("res://scripts/kit/display.gd")
const RECORD_KEYS := ["log", "first", "fly", "counted", "records", "finished", "two_played", "game_no", "coach"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("problem edges watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _wait(want: Callable, frames: int = 600) -> bool:
	for i in frames:
		if want.call():
			return true
		await process_frame
	return want.call()


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _kept(s: Node) -> String:
	var out := {}
	for k in RECORD_KEYS:
		out[k] = s.data[k]
	return JSON.stringify(out)


## A first step after which dark takes a stone and pale is left with two: the game itself ends.
func _losing_step(i: int) -> int:
	var st := Problems.start(i)
	for code in R.steps(st):
		var after := R.play(st, code)
		if after["taking"] or R.is_over(after):
			continue
		for c in Problems.reply(after, 1):
			after = R.play(after, c)
		if R.is_over(after):
			return code
	return -1


func _sheet(s: Node, n: String) -> Node:
	return s.sheet_layer.find_child(n, true, false)


func _labels(s: Node) -> String:
	return "\n".join(s.sheet_layer.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text))


func _run() -> void:
	_wipe()
	Display.clear_saved()
	root.size = Vector2i(414, 896)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await _settle()
	s.qa_reset(1)
	s.tap_point(0)
	await _never_counted(s)
	await _status_waits(s)
	await _result_stays_with_its_game(s)
	await _help_tells_the_problems_rule(s)
	await _focus(s)
	await _number_is_seen(s)
	await _asks_before_leaving(s)
	_half_a_turn_is_refused()
	s.queue_free()
	await _settle(2)
	_wipe()
	Display.clear_saved()
	print("problem edges checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Critical: a rebuild while dark's answer was shown counted the problem as a lost game.
func _never_counted(s: Node) -> void:
	var ends := 0
	for i in range(24, 36):
		var wrong := _losing_step(i)
		if wrong < 0:
			continue
		ends += 1
		var before := _kept(s)
		s.instant = false
		s.problems.open(i)
		s.problems.tap_step(wrong)
		expect(s.busy == "show", "problem %d: the answer is being shown" % (i + 1))
		await _settle(2)
		if ends % 2 == 0:
			s.sheets._set_language("de" if s.data["lang"] != "de" else "")
			s.sheets.close_sheets()
		else:
			s.rebuild()
		expect(await _wait(func() -> bool: return s.busy == "", 240), "problem %d: the screen settles after a rebuild (busy '%s')" % [i + 1, s.busy])
		await _settle(3)
		expect(_kept(s) == before, "problem %d: records and the game you left are untouched" % (i + 1))
		expect(_sheet(s, "ResultSheet") == null, "problem %d: no result sheet" % (i + 1))
		expect(s.problems.active() and s.problems.phase_of() == "refuted" and not s.undo_btn.disabled, "problem %d: refuted, and Undo works" % (i + 1))
		s._finish()
		s.sheets.show_result()
		expect(_kept(s) == before and _sheet(s, "ResultSheet") == null, "problem %d: a stray end of game does nothing" % (i + 1))
		s.instant = true
		s.problems.leave()
	expect(ends >= 6, "enough problems whose wrong step ends the game (%d)" % ends)
	s.sheets._set_language("en")
	s.sheets.close_sheets()


## The outcome was read out before dark's answer had been seen.
func _status_waits(s: Node) -> void:
	s.instant = false
	s.problems.open(12)
	s.problems.tap_step(s.problems.wrong_step())
	expect(s.busy == "show" and s.status.text == "Dark plays.", "while the answer is shown the line says so: %s" % s.status.text)
	await _wait(func() -> bool: return s.busy == "")
	expect(s.status.text == "Now the other side can stop you. Tap Undo.", "and then the outcome: %s" % s.status.text)
	s.instant = true
	s.problems.leave()


## A result that waited behind a sheet came up over a problem.
func _result_stays_with_its_game(s: Node) -> void:
	s.qa_mode("lose")
	await _settle(3)
	s.sheets.close_sheets()
	s.result_waiting = true
	s.problems.open(24)
	s.problems.tap_step(_losing_step(24))
	s.sheets.open_help()
	s.sheets.close_and_return()
	expect(_sheet(s, "ResultSheet") == null, "a waiting result does not appear over a problem")
	s.problems.leave()
	await _settle(3)
	expect(_sheet(s, "ResultSheet") != null, "it appears when you are back in its game")
	s.sheets.close_and_return()
	s.problems.open(24)
	s.problems.leave()
	await _settle(3)
	expect(_sheet(s, "ResultSheet") == null, "a result you have seen does not come back")
	s.qa_reset(1)
	s.tap_point(0)


## Help said that flying was off inside a problem that is solved by flying.
func _help_tells_the_problems_rule(s: Node) -> void:
	s.set_up({"fly": false, "two": true}, true)
	s.tap_point(3)
	s.problems.open(24)
	s.sheets.open_help()
	var text := _labels(s)
	expect(not text.contains("Flying is switched off in the menu.") and text.contains("may fly"), "in a problem, help says a side with three stones may fly")
	expect(text.contains("Pale stone with a band: yours"), "and that the pale stones are yours")
	s.sheets.close_sheets()
	s.problems.leave()
	s.sheets.open_help()
	expect(_labels(s).contains("Flying is switched off in the menu."), "back in the game, help says flying is off")
	s.sheets.close_sheets()
	s.set_up({"fly": true, "two": false}, true)
	s.tap_point(0)


## Focus was lost after the shelf, and a second Enter on "Next problem" left the problems.
func _focus(s: Node) -> void:
	s.using_keys = true
	s.sheets.open_shelf()
	await _settle()
	(_sheet(s, "Problem_12") as Button).pressed.emit()
	await _settle(3)
	expect(root.gui_get_focus_owner() in s.board.points, "opening a problem puts focus on the board")
	s.problems.tap_step(int(Problems.LIST[12]["s"]))
	for i in 3:
		s.problems.hint()
		if not s.hint_steps.is_empty():
			s.problems.tap_step(s.hint_steps[0])
	expect(s.problems.phase_of() == "solved", "solved")
	s.again_btn.grab_focus()
	s.again_btn.pressed.emit()
	await _settle(3)
	expect(s.problems.active() and root.gui_get_focus_owner() != s.again_btn, "Next problem moves focus off the button that now says Leave")
	s.problems.leave()
	await _settle(2)
	expect(root.gui_get_focus_owner() != null, "leaving keeps focus somewhere")
	s.using_keys = false


## The number was nowhere on a short screen or with Larger text.
func _number_is_seen(s: Node) -> void:
	for case in [[Vector2i(375, 600), false], [Vector2i(375, 667), true], [Vector2i(414, 896), false]]:
		root.size = case[0]
		Display.set_large_text(case[1])
		Display.apply(s)
		await _settle()
		s.problems.open(12)
		await _settle(2)
		var seen: Array = [s.title_label, s.title_sub].filter(func(l: Label) -> bool: return l.is_visible_in_tree() and l.text == "Problem 13")
		expect(seen.size() == 1, "%s: the problem's number is on the screen once" % str(case))
		s.problems.leave()
		expect(s.title_label.text == "Millpond", "%s: the name is back in the game" % str(case))
	Display.set_large_text(false)
	Display.apply(s)
	root.size = Vector2i(414, 896)
	await _settle()


## "Keep playing" did not come back to the problem.
func _asks_before_leaving(s: Node) -> void:
	expect(s.in_play(), "a game is in play")
	s.problems.open(5)
	var before := _kept(s)
	s.set_up({"level": "steady", "two": false}, false, "Level_steady")
	expect(_sheet(s, "RestartSheet") != null and s.problems.index() == 5, "another opponent asks first, and the problem is still there")
	s.sheets.close_and_return()
	expect(s.problems.index() == 5 and _kept(s) == before, "keeping the game keeps the problem")
	s.set_up({"level": "sharp", "two": false, "fly": false}, true)
	expect(not s.problems.active() and s.data["level"] == "sharp" and not 0 in s.st["by"], "a new game leaves the problem")
	s.set_up({"level": "gentle", "fly": true}, true)


## A hand-edited save that stops between dark's mill and its take handed you dark's take.
func _half_a_turn_is_refused() -> void:
	var tried := 0
	for i in Problems.count():
		var st := Problems.start(i)
		for code in R.steps(st):
			var after := R.play(st, code)
			if after["taking"] or R.is_over(after):
				continue
			for c in R.steps(after):
				if R.play(after, c)["taking"]:
					tried += 1
					expect(Save.clean({"problem": i, "problem_log": [code, c]})["problem_log"].is_empty(), "problem %d: half of dark's turn is refused" % (i + 1))
					break
			if tried > 5:
				return
	expect(tried > 0, "some dark reply closes a mill")
