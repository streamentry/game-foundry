extends SceneTree
## Today's puzzle (Daily), milestone badges and the solved line, through the real scene:
## the Today row in the Puzzles sheet, a dated solve recorded, the why sentence after a solve,
## the tenth-board milestone (named once, cleared by undo), the drawn medal on a complete group
## and the solved line staying within 24 words at 375 x 667 and 414 x 896.
const P = preload("res://scripts/puzzles.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const SOLVED_MAX := 24
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("daily and milestones watchdog")
		quit(1))
	call_deferred("_run")


func _clean_chess() -> void:
	for p in ["user://chess_puzzles_v1.json", "user://chess_puzzles_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _reset() -> void:
	_clean_chess()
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


func _words(t: String) -> int:
	var n := 0
	for w in t.split(" ", false):
		if w.strip_edges() != "":
			n += 1
	return n


func _find_button(scene: Node, prefix: String) -> Button:
	for node in scene.sheet_layer.find_children("*", "Button", true, false):
		if str((node as Button).accessibility_name).begins_with(prefix):
			return node as Button
	return null


func _has_label(scene: Node, text: String) -> bool:
	for node in scene.sheet_layer.find_children("*", "Label", true, false):
		if (node as Label).text == text:
			return true
	return false


func _heading(scene: Node, group: int) -> Label:
	var name: String = P.GROUPS[group]["name"]
	for node in scene.sheet_layer.find_children("*", "Label", true, false):
		if str((node as Label).accessibility_name).begins_with(name + ", "):
			return node as Label
	return null


## Unit checks on the shared helpers (no scene).
func _unit() -> void:
	Daily.clear_all()
	Milestones.clear_all()
	var seen := {}
	for d in range(1, 31):
		var key := "2026-12-%02d" % d
		var index := Daily.index_for(key, P.count())
		expect(index >= 0 and index < P.count(), "%s index in range" % key)
		expect(index == Daily.index_for(key, P.count()), "%s index is stable" % key)
		seen[index] = true
	expect(seen.size() == 30, "30 days give 30 different boards (%d)" % seen.size())
	expect(Daily.index_for("2026-12-01", P.count()) != Daily.index_for("2026-12-02", P.count()), "consecutive days differ")
	expect(Daily.index_for("2026-12-01", 0) == 0 and Daily.index_for("2026-12-01", 1) == 0, "no boards gives index 0")
	expect(Daily.record_solve("2026-12-01") == 1, "first daily solve starts a streak")
	expect(Daily.record_solve("2026-12-03") == 2, "one missed day is forgiven")
	expect(Daily.streak("2026-12-05") == 2, "streak still shows inside the grace window")
	expect(Daily.streak("2026-12-06") == 0, "two missed days end the streak on display")
	expect(Daily.record_solve("2026-12-03") == 2, "the same day solved twice counts once")
	expect(Daily.is_solved("2026-12-03") and not Daily.is_solved("2026-12-04"), "solved days are remembered")
	Daily.clear_all()
	expect(Daily.streak("2026-12-03") == 0 and not Daily.is_solved("2026-12-01"), "clear_all resets the daily record")

	var lines: Array[String] = []
	for i in 9:
		expect(Milestones.record("p%d" % i, P.count()) == "", "board %d gives no badge yet" % (i + 1))
	var tenth := Milestones.record("p9", P.count())
	expect(tenth == "10 boards solved. You earned the First Ten badge.", "the tenth board names its badge: %s" % tenth)
	expect(Milestones.record("p3", P.count()) == "", "re-solving a board earns nothing")
	expect(Milestones.solved_count() == 10, "ten distinct boards counted")
	Milestones.clear_all()
	expect(Milestones.solved_count() == 0 and Milestones.badges_text(P.count()) == "", "clear_all resets milestones")

	# The longest solved line (result, why, badge) must stay within the solved budget.
	for i in P.count():
		Milestones.clear_all()
		var p := P.get_puzzle(i)
		var result := "You won material." if p["kind"] == "fork" else "Checkmate."
		var line := result + " " + P.why(p)
		expect(_words(line) <= SOLVED_MAX, "puzzle %d solved line within %d words (%d)" % [i + 1, SOLVED_MAX, _words(line)])
	var worst := 0
	Milestones.clear_all()
	for i in P.count():
		var line := Milestones.record("z%d" % i, P.count())
		if line != "":
			lines.append(line)
	expect(lines.size() == 4, "badge lines at 10, 25, 50 and every board (%d)" % lines.size())
	for line in lines:
		worst = maxi(worst, _words(line))
	for i in P.count():
		var p := P.get_puzzle(i)
		var result := "You won material." if p["kind"] == "fork" else "Checkmate."
		expect(_words(result + " " + P.why(p) + " " + lines[lines.size() - 1]) <= SOLVED_MAX, "puzzle %d with the every-board line fits" % (i + 1))
	expect(worst <= 10, "badge lines stay short (%d words)" % worst)
	Milestones.clear_all()
	Daily.clear_all()


func _scene_flow() -> void:
	_reset()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	var today_index: int = Daily.index_for(Daily.today(), P.count())

	# Today's row in the Puzzles sheet.
	scene.sheets.open_list()
	await _settle(2)
	var today_btn := _find_button(scene, "Today's puzzle")
	expect(today_btn != null, "the Puzzles sheet has a Today button")
	expect(today_btn != null and today_btn.custom_minimum_size.y >= 48.0, "the Today button is at least 48 px tall")
	expect(today_btn != null and today_btn.accessibility_name.ends_with(", not solved"), "Today is named not solved until it is")
	expect(_has_label(scene, Daily.status_text(Daily.today())), "the day's status line sits under the Today button")
	today_btn.pressed.emit()
	await _settle(2)
	expect(scene.index == today_index and scene.sheet_layer.get_child_count() == 0, "Today opens the dated puzzle and closes the sheet")

	# Solving it records the day; the solved line gives the why.
	scene.qa_solve()
	expect(Daily.is_solved(Daily.today()), "solving the dated puzzle records the day")
	# An ending says how it ended (its idea was the first move, many moves ago); the others say why it works.
	var line_ok := func(text: String) -> bool:
		if P.is_ending(scene.sess.puzzle):
			return text.begins_with(scene.sess.note)
		return text.begins_with(scene.sess.note + " ") and text.contains(P.why(scene.sess.puzzle))
	expect(line_ok.call(scene.status.text), "the solved line gives the why: %s" % scene.status.text)
	# The day decides which kind that was, so look at one of each on every day.
	for id in ["m1-03", "m2-05", "fk-07", "kp-05", "kp-33"]:
		scene.qa_open(id)
		scene.qa_solve()
		expect(scene.sess.phase == "solved" and line_ok.call(scene.status.text), "%s: the solved line: %s" % [id, scene.status.text])
	expect(_words(scene.status.text) <= SOLVED_MAX, "the solved line is within %d words" % SOLVED_MAX)
	expect(not scene.status.text.contains("boards solved"), "no badge line at one board")

	# The tenth distinct board names the First Ten badge on the same line.
	var guard := 0
	for i in P.count():
		if scene.solved_count() >= 10:
			break
		if i != today_index and not scene.is_solved(i):
			scene.qa_open(P.get_puzzle(i)["id"])
			scene.qa_solve()
			guard += 1
	expect(scene.solved_count() == 10, "ten boards solved (%d)" % scene.solved_count())
	expect(scene.status.text.contains("10 boards solved. You earned the First Ten badge."), "the tenth board names the badge: %s" % scene.status.text)
	expect(scene.status.text.contains(P.why(scene.sess.puzzle)), "the badge line sits with the why")
	expect(_words(scene.status.text) <= SOLVED_MAX, "the badge solved line is within %d words (%d)" % [SOLVED_MAX, _words(scene.status.text)])
	# Undo clears the line; solving again is not new, so no badge line returns.
	scene.undo()
	expect(scene.milestone_line == "", "undo clears the badge line")
	scene.qa_solve()
	expect(not scene.status.text.contains("First Ten") and scene.milestone_line == "", "re-solving an old board names no badge")

	# The solved line fits the phone screens.
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		await _settle(3)
		var vis: Rect2 = scene.get_viewport().get_visible_rect()
		var low := 0.0
		for c in scene.find_children("*", "BaseButton", true, false):
			if (c as Control).is_visible_in_tree():
				low = maxf(low, (c as Control).get_global_rect().end.y)
		expect(low <= vis.size.y + 0.5, "%s: solved screen keeps every button on screen (%.1f of %.1f)" % [size, low, vis.size.y])
	root.size = Vector2i(414, 896)
	await _settle(2)

	# A complete group shows the medal and reads as complete.
	for idx in P.group_indices(0):
		if not scene.is_solved(idx):
			scene.qa_open(P.get_puzzle(idx)["id"])
			scene.qa_solve()
	scene.sheets.open_list()
	await _settle(2)
	var head := _heading(scene, 0)
	expect(head != null and head.accessibility_name.ends_with(", complete"), "the complete group is named complete")
	expect(head != null and head.text.contains("10 of 10 solved"), "the complete group heading reads 10 of 10 solved")
	var medal := false
	if head != null:
		for child in head.get_parent().get_children():
			if child is Control and not (child is Label) and (child as Control).custom_minimum_size == Vector2(30, 30):
				medal = true
	expect(medal, "the complete group shows a drawn medal beside its heading")
	var open_head := _heading(scene, 1)
	expect(open_head != null and not open_head.accessibility_name.ends_with(", complete"), "an unfinished group is not complete")
	today_btn = _find_button(scene, "Today's puzzle")
	expect(today_btn != null and today_btn.accessibility_name.ends_with(", solved"), "Today reads solved once it is")
	scene.sheets.close_sheets()
	scene.queue_free()
	await _settle(2)


func _run() -> void:
	_reset()
	_unit()
	await _scene_flow()
	_reset()
	print("daily and milestones checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
