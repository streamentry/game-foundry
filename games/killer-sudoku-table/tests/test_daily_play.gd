extends SceneTree
## Today's board and the journey, through the real scene: the daily board is the same Medium
## board for a date on every run, valid and uniquely solvable; playing it leaves the journey's
## board number, solved boards and progress untouched; its state survives a scene reload; the
## Boards sheet lists boards 1 to 60 and "Today's board"; and a milestone badge is awarded once.
const R = preload("res://scripts/rules.gd")
const J = preload("res://scripts/journey.gd")
const S = preload("res://scripts/solver.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const SAVE := "user://killer_sudoku_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(300.0)
	watchdog.timeout.connect(func() -> void:
		push_error("daily play watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


func _unique(p: Dictionary) -> bool:
	var solver := S.new()
	var found := solver.solve(p, [], 2, 400000)
	return found.size() == 1 and not solver.aborted and found[0] == p["solution"]


## The first empty square, filled with its solution digit through the real input path.
func _place_next(scene: Node) -> void:
	for i in R.CELLS:
		if int(scene.vals[i]) == 0:
			scene.select(i)
			scene.enter_digit(int(scene.p["solution"][i]))
			return


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).accessibility_name == text:
		return node
	for c in node.get_children():
		var found := _find_button(c, text)
		if found != null:
			return found
	return null


func _names(node: Node, out: Array) -> Array:
	if node is Button:
		out.append((node as Button).accessibility_name)
	for c in node.get_children():
		_names(c, out)
	return out


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)

	# 1. Today's board: same date, same board; valid, Medium, uniquely solvable; dates differ.
	var dates := ["2026-12-18", "2026-12-19", "2027-01-01", "2027-06-30", "2028-02-29"]
	var first := {}
	for d in dates:
		var made := J.daily(d)
		J._daily.clear()
		var again := J.daily(d)
		expect(R.valid_puzzle(made), "%s: today's board is valid" % d)
		expect(made == again, "%s: the same date gives the same board" % d)
		expect(int(made.get("diff", -1)) == 1, "%s: today's board is Medium" % d)
		expect(_unique(made), "%s: today's board has exactly one solution" % d)
		first[d] = str(made["solution"])
	expect(first[dates[0]] != first[dates[1]], "consecutive dates give different boards")

	# 2. Daily play leaves the journey alone.
	var scene := _fresh()
	await _settle(5)
	_place_next(scene)
	var journey_no: int = scene.board_no
	var solved_before := str(scene.solved)
	var progress_before := str(scene.progress)
	var vals_before := str(scene.vals)
	scene.enter_daily()
	await _settle(2)
	expect(scene.daily_mode and scene.board_no == journey_no, "today's board opens without moving the journey board")
	expect(scene.title_sub.text == "Today · Medium", "the header reads Today · Medium")
	expect(str(scene.p["solution"]) == str(J.daily(Daily.today())["solution"]), "the board on screen is today's board")
	_place_next(scene)
	_place_next(scene)
	expect(scene.filled() == 2, "two numbers go into today's board")
	expect(str(scene.solved) == solved_before, "daily play does not change the solved boards")
	expect(str(scene.progress) == progress_before, "daily play does not change the journey progress")
	expect(scene.board_no == journey_no, "daily play does not change the journey board number")
	scene.leave_daily()
	await _settle(2)
	expect(not scene.daily_mode and scene.board_no == journey_no, "leaving today's board returns to the journey board")
	expect(str(scene.vals) == vals_before, "the journey board is exactly as it was left")

	# 3. Today's board survives a scene reload.
	scene.enter_daily()
	_place_next(scene)
	var daily_vals := str(scene.vals)
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(5)
	expect(again.daily_mode and again.board_no == journey_no, "today's board is open again after a reload")
	expect(str(again.vals) == daily_vals, "today's progress is restored after a reload")
	expect(again.can_undo(), "today's undo history is restored")
	again.leave_daily()
	await _settle(2)
	expect(not again.daily_mode and not DailyBoard.was_open(Daily.today()), "closing today's board is remembered")

	# 4. Restart works on today's board and does not touch the journey.
	again.enter_daily()
	_place_next(again)
	again.restart_board()
	await _settle(2)
	expect(again.daily_mode and again.filled() == 0, "start again clears today's board")
	expect(str(again.progress) == progress_before, "restarting today's board keeps the journey progress")

	# 5. Solving today's board records the day, not a journey board.
	again.qa_fill(R.CELLS - 1)
	_place_next(again)
	await _settle(3)
	expect(again.is_done() and Daily.is_solved(Daily.today()), "solving today's board records the day")
	expect(str(again.solved) == solved_before, "solving today's board does not mark a journey board solved")
	expect(again.solve_note == "", "the first daily solve earns no badge yet")
	expect(_find_button(again.sheet_layer, "Back to the journey") != null, "the solved sheet offers Back to the journey")
	expect(_find_button(again.sheet_layer, "Next board") == null, "the solved sheet does not offer Next board for today")
	again.next_board()
	await _settle(2)
	expect(not again.daily_mode and again.board_no == journey_no, "Back to the journey returns to the journey board")

	# 6. The Boards sheet lists boards 1 to 60 and Today's board.
	again.sheets.open_boards()
	await _settle(2)
	var names := _names(again.sheet_layer, [])
	var listed := 0
	for n in range(1, J.COUNT + 1):
		for name in names:
			if str(name).begins_with("Board %d," % n):
				listed += 1
				break
	expect(listed == J.COUNT, "the Boards sheet lists all %d journey boards (%d found)" % [J.COUNT, listed])
	expect(names.has("Today's board"), "the Boards sheet has a Today's board button")
	again.sheets.close_sheets()
	again.queue_free()
	await _settle(2)

	# 7. A milestone badge is awarded once, at ten boards.
	Milestones.clear_all()
	var lines: Array[String] = []
	for n in range(1, 11):
		var line := Milestones.record("board-%d" % n, J.COUNT)
		if line != "":
			lines.append(line)
	expect(lines.size() == 1 and lines[0].contains("First Ten"), "the First Ten badge is awarded at ten boards")
	expect(Milestones.record("board-3", J.COUNT) == "", "a repeated solve awards nothing")
	expect(Milestones.solved_count() == 10, "ten boards are counted once each")

	_clean()
	print("test_daily_play: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
