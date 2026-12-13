extends SceneTree
## Kakuro hints. Two layers, one file:
##   - Fallback (next_hint): every level can be finished by hints alone, each reveal is one
##     correct digit, a wrong digit is pointed out without changing the board.
##   - Logical steps (next_step / hint_for_board): the reasoning hint names one square and
##     one reason (conflict, forced digit, only place), never reads the answer, and the
##     Hint button shows it first, reveals on the second press, and the reveal can be undone.
## The real scene's Hint button nudges first, reveals second, and the solve message notes hints.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/kakuro_rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0
## Ratchet: boards solved by forced deductions alone must not drop below this.
const FORCED_FLOOR: int = 88


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("hint test watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	HintLog.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _open_count(level: Dictionary) -> int:
	var count := 0
	for index in range(int(level["size"]) * int(level["size"])):
		if Rules.open_cell(level, index):
			count += 1
	return count


func _reference_entries(level: Dictionary, index: int) -> Array:
	var answer: Array = Rules.empty_entries(level)
	for record in Factory.reference_answer(index):
		answer[int(record[0]) * int(level["size"]) + int(record[1])] = int(record[2])
	return answer


## Fallback hints alone finish every level, one correct digit per reveal; a wrong digit is pointed out.
func _check_fallback() -> void:
	for index in range(Factory.COUNT):
		var level := Factory.make(index)
		var solution := Hints.solution_grid(level, Factory.reference_answer(index))
		var entries := Rules.empty_entries(level)
		var blanks := _open_count(level)
		var steps := 0
		var ok := true
		while steps <= blanks:
			var hint := Hints.next_hint(level, entries, solution)
			if hint["kind"] == "none":
				break
			if hint["kind"] != "reveal" or hint["cells"].size() != 1 \
					or int(hint["value"]) != int(solution[int(hint["cells"][0])]) \
					or not hint["area"].has(hint["cells"][0]) \
					or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
				ok = false
				break
			var before := entries.duplicate()
			entries[int(hint["cells"][0])] = int(hint["value"])
			var changed := 0
			for i in range(entries.size()):
				if entries[i] != before[i]:
					changed += 1
			if changed != 1:
				ok = false
				break
			steps += 1
		expect(ok and Rules.complete(level, entries), "level %d: hints alone solve it" % (index + 1))
		expect(steps == blanks, "level %d: one reveal per empty square (%d)" % [index + 1, steps])

	var level0 := Factory.make(0)
	var solution0 := Hints.solution_grid(level0, Factory.reference_answer(0))
	var wrong := Rules.empty_entries(level0)
	var off := 0
	while solution0[off] < 0:
		off += 1
	wrong[off] = int(solution0[off]) % 9 + 1
	var before_wrong := wrong.duplicate()
	var hint := Hints.next_hint(level0, wrong, solution0)
	expect(hint["kind"] == "mistake" and hint["cells"] == [off], "a wrong digit is pointed out")
	expect(wrong == before_wrong, "pointing out a mistake changes nothing")
	var combined := Hints.hint_for_board(level0, wrong, solution0)
	expect(combined["kind"] == "mistake" and combined["cells"] == [off],
		"the Hint button points at a wrong digit before any logical step")


## Logical steps: forced first hints, hint-driven solves, conflicts, solved boards, no mutation.
func _check_logical() -> void:
	var forced_only: int = 0
	for i in range(Factory.COUNT):
		var level: Dictionary = Factory.make(i)
		var reference: Array = _reference_entries(level, i)

		# a) From an empty board the first hint is forced or narrow, on an open square.
		var empty: Array = Rules.empty_entries(level)
		var first_step: Dictionary = Hints.next_step(level, empty)
		expect(first_step["kind"] == "forced" or first_step["kind"] == "narrow",
			"board %d first hint is forced or narrow" % i)
		expect(Rules.open_cell(level, int(first_step["cell"])),
			"board %d first hint names an open square" % i)
		if first_step["kind"] == "forced":
			expect(int(first_step["digit"]) == int(reference[int(first_step["cell"])]),
				"board %d forced digit matches reference answer" % i)

		# b) Hint-driven solve. Only correct digits are ever placed.
		var entries: Array = empty.duplicate()
		var used_narrow: bool = false
		var solved: bool = false
		for _iteration in range(200):
			var before: Array = entries.duplicate()
			var step: Dictionary = Hints.next_step(level, entries)
			expect(entries == before, "board %d next_step leaves entries unchanged" % i)
			if step["kind"] == "solved":
				solved = true
				break
			if step["kind"] == "forced":
				var forced_cell: int = int(step["cell"])
				expect(int(step["digit"]) == int(reference[forced_cell]),
					"board %d forced digit matches reference at cell %d" % [i, forced_cell])
				entries[forced_cell] = int(step["digit"])
			elif step["kind"] == "narrow":
				used_narrow = true
				var narrow_cell: int = int(step["cell"])
				entries[narrow_cell] = int(reference[narrow_cell])
			else:
				expect(false, "board %d hint loop got unexpected kind %s" % [i, str(step["kind"])])
				break
		expect(solved, "board %d hint-driven solve completes" % i)
		expect(Rules.complete(level, entries), "board %d hint-driven entries are complete" % i)
		if not used_narrow:
			forced_only += 1

	print("Boards solvable with forced hints only: %d of %d" % [forced_only, Factory.COUNT])

	# c) A repeated digit on board 0 gives a conflict hint on a square inside a conflicting run.
	var level0: Dictionary = Factory.make(0)
	var wrong: Array = Rules.empty_entries(level0)
	var run0: Dictionary = level0["runs"][0]
	wrong[int(run0["cells"][0])] = 1
	wrong[int(run0["cells"][1])] = 1
	var wrong_before: Array = wrong.duplicate()
	var conflict_step: Dictionary = Hints.next_step(level0, wrong)
	expect(conflict_step["kind"] == "conflict", "repeated digit gives a conflict hint")
	var inside_conflict: bool = false
	for run_index in Rules.conflicts(level0, wrong):
		if level0["runs"][run_index]["cells"].has(int(conflict_step["cell"])):
			inside_conflict = true
	expect(inside_conflict, "conflict hint names a square inside a conflicting run")
	expect(conflict_step["text"].begins_with("Start here: "), "conflict hint opens with a start-here cue")
	expect(wrong == wrong_before, "conflict hint leaves entries unchanged")
	var nudge: Dictionary = Hints.hint_for_board(level0, wrong, Hints.solution_grid(level0, Factory.reference_answer(0)))
	expect(nudge["kind"] in ["mistake", "nudge"], "a conflict is shown as a nudge or a mistake")

	# d) A solved board says so and names no square.
	var solved_step: Dictionary = Hints.next_step(level0, _reference_entries(level0, 0))
	expect(solved_step["kind"] == "solved", "solved board returns kind solved")
	expect(int(solved_step["cell"]) == -1 and int(solved_step["digit"]) == 0,
		"solved hint names no square or digit")
	expect(solved_step["text"] == "The board is already solved.", "solved hint text is calm and exact")

	# e) Explicit no-mutation check on the empty board of board 0.
	var untouched: Array = Rules.empty_entries(level0)
	var snapshot: Array = untouched.duplicate()
	Hints.next_step(level0, untouched)
	expect(untouched == snapshot, "next_step never mutates the entries it receives")


## Forced deductions alone (next_step "forced", never a narrow guess) solve whole boards. Each
## forced digit must equal the reference answer, and a board solved this way takes exactly one
## forced step per empty square. Returns how many boards were solved this way.
func _check_forced_deductions() -> int:
	var solved_count: int = 0
	for i in range(Factory.COUNT):
		var level: Dictionary = Factory.make(i)
		var reference: Array = _reference_entries(level, i)
		var entries: Array = Rules.empty_entries(level)
		var blanks: int = _open_count(level)
		var steps: int = 0
		var all_forced: bool = true
		while steps <= blanks and not Rules.complete(level, entries):
			var step: Dictionary = Hints.next_step(level, entries)
			if str(step["kind"]) != "forced":
				all_forced = false
				break
			var cell: int = int(step["cell"])
			expect(int(entries[cell]) == 0, "board %d forced step names an empty square" % i)
			expect(int(step["digit"]) == int(reference[cell]),
				"board %d deduced digit matches reference at cell %d" % [i, cell])
			entries[cell] = int(step["digit"])
			steps += 1
		if all_forced and Rules.complete(level, entries):
			solved_count += 1
			expect(steps == blanks, "board %d logic solve takes one step per empty square" % i)
	return solved_count


func _run() -> void:
	_clean()
	_check_fallback()
	_check_logical()
	var forced_solved: int = _check_forced_deductions()
	print("Boards solved by forced deductions only: %d of %d" % [forced_solved, Factory.COUNT])
	expect(forced_solved >= FORCED_FLOOR,
		"forced deductions solve at least %d boards (got %d)" % [FORCED_FLOOR, forced_solved])

	# Scene: mistake, nudge, reveal, undo, repeated hints, solve note.
	var level0 := Factory.make(0)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame
	var buttons := scene.find_children("*", "Button", true, false).filter(
		func(b: Button) -> bool: return b.text == "Hint")
	expect(buttons.size() == 1, "one Hint button")
	if buttons.size() == 1:
		var hint_button: Button = buttons[0]
		expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")
		var solution0 := Hints.solution_grid(level0, Factory.reference_answer(0))
		var off := 0
		while solution0[off] < 0:
			off += 1

		# A wrong digit on the board is the first thing the Hint points at.
		scene._select(off)
		scene._enter(int(solution0[off]) % 9 + 1)
		var with_mistake: Array = scene.state["entries"].duplicate()
		hint_button.pressed.emit()
		expect(scene.state["entries"] == with_mistake, "a mistake press leaves the board unchanged")
		expect(scene.feedback.text.begins_with("This digit"), "a mistake press names the wrong digit")
		scene._restart()

		# The first press shows the reasoning for the next step and changes nothing.
		var start: Array = scene.state["entries"].duplicate()
		hint_button.pressed.emit()
		expect(scene.state["entries"] == start, "first press only shows where to look")
		var expected_hint: Dictionary = Hints.hint_for_board(level0, start, solution0)
		expect(str(expected_hint["kind"]) != "mistake", "a clean board has no mistake to point at")
		expect(not str(expected_hint["text"]).is_empty()
				and scene.feedback.text == str(expected_hint["text"]),
			"first press explains the next step with the reasoning hint's own text")
		hint_button.pressed.emit()
		var changed := 0
		for i in range(start.size()):
			if scene.state["entries"][i] != start[i]:
				changed += 1
		expect(changed == 1, "second press fills in exactly one square")
		expect(HintLog.used("0") == 1, "the reveal is counted")
		scene._undo()
		expect(scene.state["entries"] == start, "Undo takes the hint back")
		for i in range(40):
			if Rules.complete(level0, scene.state["entries"]):
				break
			hint_button.pressed.emit()
			hint_button.pressed.emit()
		expect(Rules.complete(level0, scene.state["entries"]), "pressing Hint can finish the board")
		expect(scene.feedback.text.contains("Solved with"), "the solve message notes hints used")
		expect(hint_button.disabled, "Hint is off once the board is solved")
	scene.queue_free()
	await process_frame
	_clean()
	print("Kakuro hints: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
