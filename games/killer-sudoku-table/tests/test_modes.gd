extends SceneTree
## The Dots and Operators modes on the real scene: a save written by the live 1.0.1 build still
## loads, the tabs switch and keep each board, starting numbers are locked, hints finish a board,
## undo, restart, today's board and milestones work across modes, and progress survives a restart.
const R = preload("res://scripts/rules.gd")
const M = preload("res://scripts/modes.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Display = preload("res://scripts/kit/display.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const SAVE := "user://killer_sudoku_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("FAIL: modes watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	DailyBoard.clear_all()
	Milestones.clear_all()
	Daily.clear_all()
	for f in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _open(size := Vector2i(414, 896)) -> Node:
	root.size = size
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)
	return scene


func _again(scene: Node) -> Node:
	scene.queue_free()
	await _settle()
	return await _open()


func _run() -> void:
	_clean()
	await _old_save()
	_clean()
	await _switching()
	_clean()
	for m in ["dots", "ops"]:
		await _whole_board(m)
	_clean()
	await _daily()
	_clean()
	await _damaged()
	_clean()
	await _short_phone()
	_clean()
	await _review_findings()
	_clean()
	_badges()
	_clean()
	print("modes checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _old_save() -> void:
	var text := FileAccess.get_file_as_string("res://tests/fixtures/save_1_0_1.json")
	var old: Dictionary = JSON.parse_string(text)["state"]
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	var scene := await _open()
	expect(scene.mode == "cages" and scene.board_no == 14, "an old save opens the same cages board")
	expect(scene.vals == old["progress"]["14"]["v"].map(func(x: float) -> int: return int(x)), "its numbers are kept")
	expect(scene.notes[50] == 12, "its notes are kept")
	expect(scene.solved.has(1) and scene.solved.has(2) and scene.check_go and scene.notes_mode, "solved boards and settings are kept")
	expect(scene.undo_stack.size() == old["game"]["undo"].size(), "undo steps are kept")
	expect(Milestones.solved_count() == 2, "old solved boards count towards badges once")
	scene.set_mode("dots")
	scene = await _again(scene)
	expect(scene.mode == "dots" and scene.solved.is_empty(), "the new mode starts with nothing solved and is remembered")
	scene.set_mode("cages")
	expect(scene.board_no == 14 and int(scene.vals[40]) != 0 and scene.solved.size() == 2, "the old board is still there after a visit to Dots")
	# The live build reads these same keys, so going back a version keeps the cages (it drops the other modes).
	var now: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))["state"]
	for key in old:
		expect(now.has(key), "the save keeps the old key %s" % key)
	expect(now["progress"]["14"] == old["progress"]["14"], "the old progress format is unchanged")
	scene.queue_free()
	await _settle()


func _switching() -> void:
	var scene := await _open()
	expect(scene.tabs_row.is_visible_in_tree() and scene.tabs.size() == 3, "three mode tabs are on the first screen")
	for b in scene.tabs.values():
		expect(b.size.y >= 44.0 and b.size.x >= 44.0, "tab %s is easy to tap" % b.text)
	scene.select(3)
	scene.enter_digit(int(scene.p["solution"][3]))
	var cages: Array = scene.vals.duplicate()
	scene.tabs["dots"].pressed.emit()
	expect(scene.mode == "dots" and scene.p["mode"] == "dots", "one tap opens a dots board")
	expect(scene.status.text == M.TIPS["dots"][0], "its one-line rule shows")
	expect(scene.coach_step > 0 or scene.hint.is_empty(), "the cages coach stays out of other modes")
	var given: int = scene.p["givens"][0]
	var kept := int(scene.vals[given])
	scene.select(given)
	scene.enter_digit(kept % 9 + 1)
	expect(int(scene.vals[given]) == kept and scene.note != "", "a starting number cannot be changed, and it says so")
	scene.erase()
	expect(int(scene.vals[given]) == kept, "a starting number cannot be erased")
	scene.set_notes_mode(true)
	scene.enter_digit(4)
	expect(int(scene.notes[given]) == 0, "a starting number takes no notes")
	scene.set_notes_mode(false)
	var free := range(81).filter(func(i: int) -> bool: return not scene.is_given(i))[0] as int
	scene.select(free)
	scene.enter_digit(int(scene.p["solution"][free]))
	expect(scene.status.text == M.TIPS["dots"][1], "the second tip explains a missing dot")
	scene.tabs["ops"].pressed.emit()
	expect(scene.mode == "ops" and scene.status.text == M.TIPS["ops"][0] and scene.filled() == 0, "operators opens empty with its own rule")
	scene.tabs["cages"].pressed.emit()
	expect(scene.vals == cages and scene.can_undo(), "the cages board and its undo are kept")
	scene.tabs["dots"].pressed.emit()
	expect(int(scene.vals[free]) != 0 and scene.can_undo(), "the dots board and its undo are kept")
	scene.undo()
	expect(int(scene.vals[free]) == 0 and int(scene.vals[given]) == kept, "undo in dots leaves the starting numbers")
	scene.redo()
	scene = await _again(scene)
	expect(scene.mode == "dots" and int(scene.vals[free]) != 0 and scene.can_undo(), "dots resumes after closing the game")
	scene.restart_board()
	expect(scene.filled() == scene.p["givens"].size(), "starting again brings back only the starting numbers")
	for m in M.IDS:
		scene.set_mode(m)
		scene.sheets.open_help()
		await _settle(1)
		scene.sheets.open_boards()
		await _settle(1)
		scene.sheets.close_sheets()
	# Lists open a board of another mode directly.
	scene.goto_board(40, "dots")
	expect(scene.mode == "dots" and scene.board_no == 40, "a board can be opened from another mode's list")
	scene.goto_board(75, "ops")
	expect(scene.p["mode"] == "ops" and scene.p == M.puzzle("ops", 75), "boards go on after 60")
	scene.queue_free()
	await _settle()


func _whole_board(m: String) -> void:
	var scene := await _open()
	scene.set_mode(m)
	scene.goto_board(60)
	var guard := 0
	while not scene.is_done() and guard < 200:
		scene.give_hint()
		expect(scene.hint.get("kind", "") != "solution", "%s: a hint always has a reason" % m)
		scene.give_hint()
		guard += 1
	expect(scene.is_done() and scene.solved.has(60), "%s: hints alone finish the hardest board" % m)
	await _settle()
	expect(scene.sheet_layer.get_child_count() > 0, "%s: the solved sheet opens" % m)
	expect(not scene.can_undo(), "%s: a finished board stays finished" % m)
	scene.next_board()
	expect(scene.mode == m and scene.board_no == 61, "%s: next board stays in the mode" % m)
	scene.select(range(81).filter(func(i: int) -> bool: return not scene.is_given(i))[0])
	var right := int(scene.p["solution"][scene.sel])
	scene.check_go = true
	scene.enter_digit(right % 9 + 1)
	expect(scene.wrong_cells() == [scene.sel], "%s: check as I go marks a wrong number" % m)
	scene.give_hint()
	expect(scene.hint["kind"] == "wrong", "%s: a hint points at the wrong number first" % m)
	scene.queue_free()
	await _settle()


func _daily() -> void:
	var scene := await _open()
	scene.set_mode("ops")
	scene.select(5)
	scene.enter_digit(int(scene.p["solution"][5]))
	var before: Array = scene.vals.duplicate()
	scene.open_daily()
	expect(scene.daily_mode and scene.mode == "cages" and not scene.p.has("mode"), "today's board is a cages board")
	scene.select(7)
	scene.enter_digit(3)
	scene = await _again(scene)
	expect(scene.daily_mode and int(scene.vals[7]) == 3, "today's board resumes")
	scene.leave_daily()
	expect(scene.mode == "ops" and scene.vals == before and scene.can_undo(), "leaving it returns to the operators board with its undo")
	scene.open_daily()
	scene.tabs["dots"].pressed.emit()
	expect(not scene.daily_mode and scene.mode == "dots", "a tab leaves today's board")
	scene.set_mode("cages")
	expect(scene.filled() == 0 and scene.board_no == 1 and not scene.can_undo(), "today's moves never reach the cages journey")
	scene.open_daily()
	expect(int(scene.vals[7]) == 3 and scene.can_undo(), "today's board kept its own moves")
	scene.tabs["cages"].pressed.emit()
	expect(not scene.daily_mode and scene.mode == "cages", "the cages tab goes back to the journey")
	scene.queue_free()
	await _settle()


func _damaged() -> void:
	for modes in [7, [], {"dots": 3, "ops": {"board_no": "x", "progress": {"1": {"v": [1], "n": []}}, "game": []}}, {"dots": {"board_no": -4, "solved": "no"}}]:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(JSON.stringify({"version": 1, "state": {"board_no": 3, "mode": "dots", "modes": modes, "tips_done": 5}}))
		f.close()
		var scene := await _open()
		expect(scene.mode == "dots" and scene.board_no == 1 and not scene.p.is_empty(), "damaged mode data starts fresh: %s" % str(modes).left(30))
		scene.set_mode("cages")
		expect(scene.board_no == 3, "and leaves the cages alone")
		scene.queue_free()
		await _settle()
	# A save that disagrees with a starting number is put right.
	var v: Array = []
	v.resize(81)
	v.fill(5)
	var n: Array = v.map(func(_x: int) -> int: return 0)
	var f2 := FileAccess.open(SAVE, FileAccess.WRITE)
	f2.store_string(JSON.stringify({"version": 1, "state": {"mode": "dots", "modes": {"dots": {"board_no": 1, "progress": {"1": {"v": v, "n": n}}}}}}))
	f2.close()
	var s := await _open()
	expect(s.p["givens"].all(func(c: int) -> bool: return int(s.vals[c]) == int(s.p["solution"][c])), "starting numbers always match the puzzle")
	s.queue_free()
	await _settle()


func _short_phone() -> void:
	# Real windows of short phones: the page is scaled down, so measure in points on the glass.
	for size in [Vector2i(360, 640), Vector2i(375, 667), Vector2i(414, 896)]:
		var scene := await _open(size)
		scene.set_mode("dots")
		await _settle(4)
		var k: float = root.get_final_transform().get_scale().x
		for b in scene.tabs.values():
			expect(b.size.y * k >= 44.0 and b.size.x * k >= 44.0, "%s: tab %s is 44 pt (%.1f x %.1f)" % [size, b.text, b.size.x * k, b.size.y * k])
		expect(scene.board.size.x * k / 9.0 >= 38.0, "%s: squares are %.1f pt" % [size, scene.board.size.x * k / 9.0])
		expect(scene.page.get_combined_minimum_size().y + 16.0 <= scene.size.y + 1.0, "%s: everything fits without scrolling" % size)
		scene.queue_free()
		await _settle()


## Things an independent review found wrong before release.
func _review_findings() -> void:
	var scene := await _open()
	Display.set_large_text(true)
	await _settle()
	var big: int = scene.tabs["dots"].get_theme_font_size("font_size")
	expect(big == 20, "Larger text enlarges the tabs")
	for m in ["dots", "ops", "cages", "dots"]:
		scene.set_mode(m)
		await _settle()
		for b in scene.tabs.values():
			expect(b.get_theme_font_size("font_size") == big, "switching modes keeps Larger text")
	Display.set_large_text(false)
	await _settle()
	expect(scene.tabs["dots"].get_theme_font_size("font_size") == 16, "and turning it off works")
	scene.give_hint()
	expect(scene.why_text != "", "a dots hint has a reason")
	scene.open_daily()
	expect(scene.why_text == "", "today's board does not show the dots reason")
	scene.leave_daily()
	scene.select(scene.p["givens"][0])
	expect(scene.board.accessibility_name == "Dots" and scene.board.accessibility_description.contains("part of the puzzle"), "a screen reader hears the mode and the locked number")
	scene.sheets.open_menu()
	expect(scene.sheet_layer.find_child("CageSumsToggle", true, false) == null, "no Cage sums switch where there are no cages")
	scene.sheets.close_sheets()
	scene.set_notes_mode(true)
	scene.select(80)
	expect(scene.status.text.begins_with("Pencil on"), "Notes says it is on, tip or not")
	scene.queue_free()
	await _settle()


func _badges() -> void:
	# Someone who finished all 60 boards in an older version keeps the Every Board badge.
	var keys: Array = range(1, 61).map(func(n: int) -> String: return "board-%d" % n)
	var f := FileAccess.open(Milestones.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"solved": keys}))
	f.close()
	Milestones._loaded = false
	expect(Milestones.badges_text(M.TOTAL).contains("Every Board"), "an earned Every Board badge is never lost")
	expect(Milestones.next_text(M.TOTAL).contains("40 more"), "the next goal counts all modes")
	Milestones.record("dots-1", M.TOTAL)
	Milestones._loaded = false
	expect(Milestones.badges_text(M.TOTAL).contains("Every Board") and Milestones.solved_count() == 61, "and still after more boards")
	for n in range(2, 121):
		if n != 120:
			Milestones.record("ops-%d" % n, M.TOTAL)
	expect(Milestones.solved_count() == 179 and Milestones.next_text(M.TOTAL) == "", "an earned badge is not a goal again")
	expect(Milestones.record("last", M.TOTAL) == "", "and is not awarded twice")
	Milestones.clear_all()
	for n in 60:
		Milestones.record("dots-%d" % n, M.TOTAL)
	Milestones._loaded = false
	expect(not Milestones.badges_text(M.TOTAL).contains("Every Board"), "60 of 180 does not earn it now")
