extends SceneTree
## Journey checks: undo stress, old-save reload, and the run-20261202-1403 features.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://playtest_v1.json"
var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _initialize() -> void:
	call_deferred("run")


func fresh_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.qa_quiet = true
	scene.motion.reduced_motion = true
	return scene


func drop(scene: Node) -> void:
	scene.queue_free()
	await process_frame


func state_of(scene: Node) -> Dictionary:
	return {"a": scene.a.duplicate(true), "excluded": scene.excluded.duplicate(), "marked": scene.marked.duplicate()}


## 1,000 random taps, clue strikes and undos; every undo must restore the exact earlier state.
func test_undo_stress() -> void:
	var scene: Node = await fresh_scene()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261202
	for case_index in [0, 13]:
		scene.level(case_index)
		scene.restart_case()
		scene.history.clear()
		var stack: Array = []
		var n: int = scene.puzzle()["people"].size()
		var clues: int = scene.puzzle()["text"].size()
		for step in 1000:
			var r := rng.randi_range(0, 9)
			if r <= 1 and not stack.is_empty():
				scene.undo()
				var want: Dictionary = stack.pop_back()
				check(state_of(scene) == want, "undo restores state (case %d step %d)" % [case_index, step])
			elif r == 2:
				stack.append(state_of(scene))
				scene.toggle_mark(rng.randi_range(0, clues - 1))
			else:
				scene.select_group(rng.randi_range(0, 1))
				var before := state_of(scene)
				var depth: int = scene.history.size()
				scene.tap_cell(rng.randi_range(0, n - 1), rng.randi_range(0, n - 1))
				if scene.history.size() > depth:
					stack.append(before)
			scene._close_sheets()
			check(R.valid(scene.a, n), "board stays valid (case %d step %d)" % [case_index, step])
		check(stack.size() == scene.history.size(), "history depth matches (case %d)" % case_index)
	await drop(scene)


## A save written with float numbers and the legacy top-level "a" key still resumes.
func test_old_save_reload() -> void:
	var legacy := {"version": 1, "state": {"level": 13.0, "a": [[1.0, -1.0, -1.0, -1.0], [-1.0, -1.0, -1.0, -1.0]],
		"completed": [0.0, 2.0], "guided": [2.0], "marks": {"13": [0.0, 3.0]}, "excluded": {"13": [5.0]},
		"coach": 3.0, "auto_cross": false}}
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(legacy))
	f.close()
	var scene: Node = await fresh_scene()
	check(scene.index == 13, "legacy level index resumes")
	check(scene.a == [[1, -1, -1, -1], [-1, -1, -1, -1]], "legacy board loads as ints")
	check(typeof(scene.a[0][0]) == TYPE_INT, "board cells are ints")
	check(not R.complete(scene.puzzle(), scene.a), "half-done legacy board is not complete")
	check(not 13 in scene.completed, "half-done board not filed as closed")
	check(scene.completed == [0, 2] and scene.guided == [2], "closed and guided lists resume")
	check(scene.marked == [0, 3] and scene.excluded == [5], "struck clues and pencil crosses resume")
	check(scene.auto_cross == false, "auto-cross preference resumes")
	await drop(scene)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


## Check counts wrong confirmed squares and pencil crosses on true matches, and never names squares.
func test_check_counts_crosses() -> void:
	var scene: Node = await fresh_scene()
	scene.level(0)
	scene.restart_case()
	var c: Dictionary = scene.puzzle()
	var answer: Array = c["answer"]
	var n: int = c["people"].size()
	scene.check_case()
	check(scene.note == "Every mark fits so far.", "empty board reports every mark fits")
	scene.toggle_exclusion(0, 0, answer[0][0])
	scene.choose(1, 2, (answer[1][2] + 1) % n)
	scene.check_case()
	check("1 confirmed square disagrees with the clues." in scene.note, "one wrong square is counted")
	check("1 pencil cross rules out a true match." in scene.note, "one cross on a true match is counted")
	scene.undo()
	scene.undo()
	scene.check_case()
	check(scene.note == "Every mark fits so far.", "undo back to blank reports every mark fits")
	await drop(scene)


## The square that completes the board is remembered, named on CASE CLOSED and ringed in red pencil.
func test_last_piece() -> void:
	var scene: Node = await fresh_scene()
	scene.level(0)
	scene.restart_case()
	var answer: Array = scene.puzzle()["answer"]
	var n: int = scene.puzzle()["people"].size()
	for g in 2:
		for p in n:
			scene.choose(g, p, answer[g][p])
	check(scene.last_piece == [1, n - 1, answer[1][n - 1]], "completing square is remembered")
	check(scene.last_piece_label != null, "closed sheet has a last piece label")
	if scene.last_piece_label != null:
		var text: String = scene.last_piece_label.text
		check(text.begins_with("Last piece: "), "last piece label has its prefix")
		check(text.contains(scene.puzzle()["people"][n - 1]), "last piece label names the person")
	scene._close_sheets()
	scene.select_group(1)
	check(scene.cell_marks[(n - 1) * n + answer[1][n - 1]].ringed == true, "last square is ringed")
	var ringed_count := 0
	for m in scene.cell_marks:
		if m.ringed:
			ringed_count += 1
	check(ringed_count == 1, "exactly one square is ringed")
	scene.select_group(0)
	ringed_count = 0
	for m in scene.cell_marks:
		if m.ringed:
			ringed_count += 1
	check(ringed_count == 0, "no square is ringed in the other table")
	scene.undo()
	check(scene.last_piece.is_empty(), "undo clears the last piece")
	scene.select_group(1)
	ringed_count = 0
	for m in scene.cell_marks:
		if m.ringed:
			ringed_count += 1
	check(ringed_count == 0, "no square is ringed after undo")
	await drop(scene)


## Today's case opens from the Casebook, and the sixth closed file shows its milestone once only.
func test_today_and_milestones() -> void:
	var scene: Node = await fresh_scene()
	check(scene.today_index() >= 12 and scene.today_index() < 24, "today's case is a FILES entry")
	scene.daily()
	check(scene.index == scene.today_index(), "daily() opens today's case")
	scene._open_casebook()
	var found := false
	for b in scene.sheet_layer.find_children("*", "Button", true, false):
		if b.text.contains("Today's case · ") and b.text.contains(R.catalog()[scene.today_index()]["title"]):
			found = true
	check(found, "casebook shows today's case by name")
	scene._close_sheets()
	scene.completed = [0, 1, 2, 3, 4]
	scene.level(5)
	scene.restart_case()
	var answer: Array = scene.puzzle()["answer"]
	var n: int = scene.puzzle()["people"].size()
	for g in 2:
		for p in n:
			scene.choose(g, p, answer[g][p])
	check(scene.milestone_label != null, "sixth closed file shows a milestone")
	if scene.milestone_label != null:
		check(scene.milestone_label.text.begins_with("Six files closed"), "sixth milestone reads as expected")
	scene._close_sheets()
	scene.undo()
	scene.choose(1, n - 1, answer[1][n - 1])
	check(scene.completed.size() == 6, "re-solving an already filed case does not file it twice")
	check(scene.milestone_label == null, "no milestone when the case was already filed")
	await drop(scene)


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await test_undo_stress()
	await test_old_save_reload()
	await test_check_counts_crosses()
	await test_last_piece()
	await test_today_and_milestones()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("JOURNEY_FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
