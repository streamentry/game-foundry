extends SceneTree
## Mill problems on the play screen (idea 1): every problem solved through the taps, wrong first
## steps refuted and undone, the game you left untouched, restarts at every stage, damaged saves,
## the menu and the shelf, hints and names. Positions and the solver are checked in test_problems.gd.
const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Save = preload("res://scripts/save.gd")
const START_TWO := "Close a mill within two turns."
const REFUTED := "Now the other side can stop you. Tap Undo."
const SOLVED := "Solved. Nothing could stop it."
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		push_error("problem play watchdog")
		quit(1))
	call_deferred("_run")


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	return scene


## Reopens the game as after a restart: the scene is freed and built again from the saved file.
func _restart(s: Node) -> Node:
	s.queue_free()
	await _settle(2)
	return await _open()


func _normal(s: Node) -> Dictionary:
	return {"log": s.data["log"].duplicate(), "first": s.data["first"], "fly": s.data["fly"],
		"two": s.data["two"], "records": s.data["records"].duplicate(true), "counted": s.data["counted"],
		"game_no": s.data["game_no"], "finished": s.data["finished"], "coach": s.data["coach"],
		"two_played": s.data["two_played"]}


func _keeping(s: Node, i: int) -> int:
	for code in R.steps(s.st):
		var closes := R.closes_mill(s.st["board"], 0, R.from(code), R.to(code))
		if closes or (Problems.turns_left(i, s.st) >= 2 and Problems.keeps(s.st, code, Problems.turns_left(i, s.st))):
			return code
	return -1


func _run() -> void:
	_wipe()
	root.size = Vector2i(414, 896)
	var s := await _open()
	await _wrong_first(s)
	await _normal_untouched(s)
	await _solve_all(s)
	s = await _restart(s)
	s = await _restarts(s)
	await _menu_and_shelf(s)
	await _damaged_saves(s)
	_wipe()
	s.queue_free()
	await _settle(2)
	print("problem play checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Problems 1 to 12 with a wrong first step: refuted, undone to the exact start, then solved.
func _wrong_first(s: Node) -> void:
	var refuted := 0
	for i in 12:
		s.problems.open(i)
		var wrong: int = s.problems.wrong_step()
		expect(wrong >= 0, "problem %d has a wrong first step" % (i + 1))
		if wrong < 0:
			continue
		s.problems.tap_step(wrong)
		if s.status.text == REFUTED and not s.undo_btn.disabled and s.hint_btn.disabled:
			refuted += 1
		expect(s.status.text == REFUTED, "problem %d: a wrong step is refuted (%s)" % [i + 1, s.status.text])
		expect(s.sheet_layer.get_child_count() == 0, "problem %d opens no sheet" % (i + 1))
		s.undo_btn.pressed.emit()
		expect(s.st["log"].is_empty() and s.st["board"] == Problems.start(i)["board"], "problem %d: Undo returns to the start" % (i + 1))
		expect(s.status.text.begins_with("Close a mill within"), "problem %d: the start line is back" % (i + 1))
		expect(s.undo_btn.disabled, "problem %d: Undo is off at the start" % (i + 1))
		s.problems.tap_step(int(Problems.LIST[i]["s"]))
		s.problems.leave()
	expect(refuted >= 10, "a wrong first step is refuted in at least 10 problems (%d)" % refuted)
	s.problems.leave()
	s.problems.open(0)
	s.problems.tap_step(s.problems.wrong_step())
	s.again_btn.pressed.emit()
	expect(not s.problems.active() and s.again_btn.text == "Replay" and s.undo_btn.visible, "Leave shows the game you left")


## The game you left keeps its log, first, fly, records, counts, coach and game number.
func _normal_untouched(s: Node) -> void:
	s.qa_mode("place")
	await _settle(2)
	var before := _normal(s)
	s.problems.open(20)
	s.problems.tap_step(_keeping(s, 20))
	s.problems.tap_step(_keeping(s, 20))
	s.problems.leave()
	await _settle(2)
	expect(_normal(s) == before, "the game you left is byte-identical after a problem")
	expect(not s.problems.active() and s.data["problem"] == -1, "leaving clears the open problem")


## Every problem solved through the taps: the stored first step, then steps that keep the promise.
func _solve_all(s: Node) -> void:
	for i in Problems.count():
		s.problems.open(i)
		expect(s.problems.phase_of() == "play" and s.st["log"].is_empty(), "problem %d opens at its start" % (i + 1))
		expect(s.title_sub.text == "Problem %d" % (i + 1) or not s.title_sub.visible, "problem %d names itself in the title" % (i + 1))
		s.problems.tap_step(int(Problems.LIST[i]["s"]))
		if s.problems.phase_of() == "play":
			var said := "Two turns left. Close a mill in time." if int(Problems.LIST[i]["n"]) == 3 else "Last turn. Close a mill."
			expect(s.status.text == said, "problem %d: the turns left are said (%s)" % [i + 1, s.status.text])
		var guard := 0
		while s.problems.phase_of() == "play" and guard < 6:
			guard += 1
			var pick := _keeping(s, i)
			if pick < 0:
				break
			s.problems.tap_step(pick)
		expect(s.problems.phase_of() == "solved", "problem %d is solved (%s)" % [i + 1, s.status.text])
		expect(i in s.data["solved"] and s.status.text == SOLVED, "problem %d is ticked and says so" % (i + 1))
		expect(s.sheet_layer.get_child_count() == 0 and not s.undo_btn.visible and s.again_btn.text == "Next problem", "problem %d: only Next problem is left" % (i + 1))
		expect(s.st["taking"] == true and s.busy == "", "problem %d: the pale mill waits for no take" % (i + 1))
		s.problems.tap_step(int(Problems.LIST[i]["s"]))
		expect(s.status.text == SOLVED, "problem %d: taps after solving change nothing" % (i + 1))
		if i == 0:
			s.problems.again()
			expect(s.problems.active() and s.problems.index() == 1, "Next problem opens the next unsolved one")
		s.problems.leave()
	expect(s.data["solved"].size() == 48, "all 48 are solved (%d)" % s.data["solved"].size())
	s.problems.open(47)
	s.problems.tap_step(int(Problems.LIST[47]["s"]))
	var guard := 0
	while s.problems.phase_of() == "play" and guard < 6:
		guard += 1
		s.problems.tap_step(_keeping(s, 47))
	s.problems.again()
	expect(s.sheet_layer.find_child("ProblemShelf", true, false) != null, "Next problem after the last shelf opens the shelf")
	expect(s.sheet_layer.find_child("AllSolved", true, false).text == "All problems solved." and s.sheet_layer.find_child("NextProblem", true, false) == null, "the shelf says all are solved")
	s.sheets.close_sheets()
	s.problems.leave()


## Stages before, between and after: each one comes back as it was. Returns the scene last built.
func _restarts(s: Node) -> Node:
	s.problems.open(3)
	s = await _restart(s)
	expect(s.problems.active() and s.problems.index() == 3 and s.st["log"].is_empty(), "restart: a problem at its start comes back")
	s.problems.tap_step(s.problems.wrong_step())
	s = await _restart(s)
	expect(s.problems.active() and s.problems.phase_of() == "refuted" and s.status.text == REFUTED, "restart: a refuted problem comes back refuted")
	s.problems.leave()
	var quiet := _quiet_first()
	s.problems.open(quiet)
	s.st = R.play(s.st, int(Problems.LIST[quiet]["s"]))
	s.persist()
	s = await _restart(s)
	expect(s.problems.active() and s.problems.index() == quiet and s.st["log"].size() == 2 and s.st["turn"] == 0, "restart between a step and dark's reply: dark answers on resume")
	s.problems.leave()
	s.problems.open(12)
	s.problems.tap_step(int(Problems.LIST[12]["s"]))
	if s.problems.phase_of() == "play":
		s.problems.tap_step(_keeping(s, 12))
	s = await _restart(s)
	expect(s.problems.active() and s.problems.phase_of() == "solved" and 12 in s.data["solved"], "restart: a solved problem comes back solved")
	s.problems.leave()
	s = await _restart(s)
	expect(not s.problems.active() and s.data["solved"].has(12), "restart: the solved list survives leaving")
	return s


## The first problem whose stored first step does not close a mill, so dark still has to answer.
func _quiet_first() -> int:
	for i in Problems.count():
		var st := Problems.start(i)
		if not R.closes_mill(st["board"], 0, -1, int(Problems.LIST[i]["s"])):
			return i
	return -1


## The menu, the shelf and Back, and the way back to the game.
func _menu_and_shelf(s: Node) -> void:
	s.problems.leave()
	s.sheets.open_menu()
	await _settle(3)
	var menu: Control = s.sheet_layer.find_child("MenuSheet", true, false)
	expect(menu != null and menu.get_child(1).name == "NewGame" and menu.get_child(2).name == "MillProblems", "Mill problems sits right under New game")
	expect(s.sheet_layer.find_child("BackToGame", true, false) == null, "no Back to your game without a problem")
	(s.sheet_layer.find_child("MillProblems", true, false) as Button).pressed.emit()
	await _settle(4)
	var shelf: Control = s.sheet_layer.find_child("ProblemShelf", true, false)
	expect(shelf != null, "the shelf opens from the menu")
	expect((s.sheet_layer.find_child("SolvedLine", true, false) as Label).text == "Solved: 48 of 48", "the shelf counts the solved ones")
	var numbers: Array = s.sheet_layer.find_children("Problem_*", "Button", true, false)
	expect(numbers.size() == 48, "48 numbers on the shelf (%d)" % numbers.size())
	var named: Button = s.sheet_layer.find_child("Problem_0", true, false)
	expect(named.accessibility_name == "Problem 1, solved" and named.custom_minimum_size.x >= 48, "a solved number is named and at least 48 pt")
	expect(root.gui_get_focus_owner() == s.sheet_layer.find_child("CloseButton", true, false), "with all solved, focus starts on Close")
	var all_solved: Array = s.data["solved"]
	s.data["solved"] = [0, 2]
	s.sheets.open_shelf()
	await _settle(4)
	var next: Button = s.sheet_layer.find_child("NextProblem", true, false)
	expect(next != null and root.gui_get_focus_owner() == next, "focus starts on Next problem")
	next.pressed.emit()
	await _settle(2)
	expect(s.problems.index() == 1, "Next problem opens the first unsolved one")
	s.problems.leave()
	s.data["solved"] = all_solved
	s.sheets.open_shelf()
	await _settle(4)
	s.sheets.back()
	await _settle(4)
	expect(s.sheet_layer.find_child("MenuSheet", true, false) != null and root.gui_get_focus_owner() == s.sheet_layer.find_child("MillProblems", true, false), "Back returns to the menu on Mill problems")
	s.sheets.close_sheets()
	s.problems.open(4)
	s.sheets.open_menu()
	await _settle(4)
	var back: Button = s.sheet_layer.find_child("BackToGame", true, false)
	expect(back != null and s.sheet_layer.find_child("MenuSheet", true, false).get_child(1) == back, "Back to your game is the menu's first button")
	expect(root.gui_get_focus_owner() == back, "focus starts on Back to your game")
	back.pressed.emit()
	await _settle(3)
	expect(not s.problems.active() and s.sheet_layer.get_child_count() == 0, "Back to your game leaves the problem and closes the menu")
	s.problems.open(6)
	s.sheets.open_menu()
	await _settle(2)
	(s.sheet_layer.find_child("NewGame", true, false) as Button).pressed.emit()
	await _settle(2)
	if s.in_play():
		expect(s.problems.index() == 6 and s.sheet_layer.find_child("RestartSheet", true, false) != null, "New game from a problem asks first while a game is in play")
		(s.sheet_layer.find_child("RestartYes", true, false) as Button).pressed.emit()
		await _settle(2)
	expect(not s.problems.active() and s.sheet_layer.get_child_count() == 0, "New game from a problem leaves the problem")
	s.data["two"] = true
	s.data["fly"] = false
	s.problems.open(9)
	expect(s.st["fly"] and not s.data["fly"] and s.data["two"], "a problem plays with flying, whatever the game's settings say")
	s.problems.leave()
	expect(s.data["two"] and not s.data["fly"] and not s.st["fly"], "two players and flying off are kept after a problem")
	s.data["two"] = false
	s.data["fly"] = true
	s.sheets.close_sheets()
	# The computer's turn in the game you left resumes when the problem is left.
	s.data["first"] = 1
	s.st = R.new_game(1, true)
	s.persist()
	s.problems.open(12)
	s.problems.leave()
	expect(s.st["log"].size() > 0 and s.st["turn"] == 0 and s.busy == "", "leaving resumes the computer's turn in the game you left")
	s.problems.leave()
	# Hints explain themselves, and the help sheet starts with the problem's heading.
	s.problems.open(0)
	s.hint()
	var hint_ok: bool = s.hint_steps == [int(Problems.LIST[0]["s"])]
	expect(hint_ok and s.status.text == "Try the dashed orange mark. Tap ? for why.", "the hint shows the first step")
	expect(s.hint_why == "After this step the other side cannot stop your mill.", "the hint has its reason")
	s.sheets.open_help()
	await _settle(3)
	var help: Control = s.sheets.help_sheet()
	expect(help.find_child("WhyLabel", true, false).text == s.hint_why, "Why? in a problem gives the hint's reason")
	expect((help.get_child(0) as Label).text == "Mill problems", "the help sheet starts with Mill problems")
	s.sheets.close_and_return()
	s.problems.leave()
	s.sheets.close_sheets()


## Damaged saves fall back without losing the game you left.
func _damaged_saves(_s: Node) -> void:
	var raw := Save.defaults()
	raw["log"] = [R.place_code(0)]
	raw["problem"] = 99
	var out := Save.clean(raw)
	expect(out["problem"] == -1 and out["log"] == [R.place_code(0)], "index 99 falls back and the game is kept")
	raw["problem"] = "3"
	expect(Save.clean(raw)["problem"] == -1, "a string index falls back")
	raw["problem"] = 0
	raw["problem_log"] = [999]
	out = Save.clean(raw)
	expect(out["problem"] == 0 and out["problem_log"] == [], "an illegal problem step starts the problem again")
	raw["problem_log"] = [Problems.LIST[0]["s"], "x"]
	expect(Save.clean(raw)["problem_log"] == [], "a string step starts the problem again")
	raw["problem_log"] = [int(Problems.LIST[0]["s"])]
	expect(Save.clean(raw)["problem_log"] == [int(Problems.LIST[0]["s"])], "a legal first step is kept")
	raw["solved"] = ["a", 3, 3.0, 99, -1, 2, 47]
	expect(Save.clean(raw)["solved"] == [2, 3, 47], "solved keeps whole numbers in range once: %s" % str(Save.clean(raw)["solved"]))
	var old := Save.defaults()
	old.erase("problem")
	old.erase("problem_log")
	old.erase("solved")
	var old_out := Save.clean(old)
	expect(old_out["problem"] == -1 and old_out["solved"] == [], "a save without the new fields loads as before")
