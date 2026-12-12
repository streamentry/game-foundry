extends SceneTree
## Word Search Shores hints: every shore can be finished by reveal hints alone,
## each reveal marks exactly one word, mistakes are pointed out without changing
## the board, and the real scene's Hint button nudges first, reveals second, and
## the reveal can be undone.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
var checks: int = 0
var failures: int = 0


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
	DailyBoard.clear_all()
	HintLog.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _run() -> void:
	_clean()
	# Pure: reveal hints alone finish every shore, one word per reveal.
	for index in range(Factory.COUNT):
		var level := Factory.make(index)
		var paths := Factory.reference_paths(index)
		var entries := Rules.blank(level)
		var steps := 0
		var ok := true
		var labelled := true
		while steps <= paths.size():
			var hint := Hints.next_hint(level, entries, paths)
			if hint["kind"] == "none":
				break
			if hint["kind"] != "reveal" or hint["cells"].size() != 1 or int(entries[int(hint["cells"][0])]) != 0:
				ok = false
				break
			var word := int(hint["cells"][0])
			var line: Array = hint["area"]
			for cell in paths[word]:
				if not line.has(int(cell)):
					ok = false
			labelled = labelled and not str(hint["text"]).is_empty() and not str(hint["reveal_text"]).is_empty()
			entries[word] = int(hint["value"])
			steps += 1
		expect(ok and Rules.complete(level, entries), "shore %d: hints alone finish it" % (index + 1))
		expect(steps == paths.size(), "shore %d: one reveal per word (%d)" % [index + 1, steps])
		expect(labelled, "shore %d: every hint has text and reveal text" % (index + 1))

	# Pure: a stray first letter is pointed out and the board is left alone.
	var level0 := Factory.make(0)
	var paths0 := Factory.reference_paths(0)
	var entries0 := Rules.blank(level0)
	var stray := -1
	for cell in range(36):
		var starts := false
		for other in range(36):
			var word := Rules.matched_word(level0, cell, other)
			if other != cell and word >= 0 and int(entries0[word]) == 0:
				starts = true
		if not starts:
			stray = cell
			break
	expect(stray >= 0, "shore 1 has a letter that starts no word")
	var before := entries0.duplicate()
	var mistake := Hints.next_hint(level0, entries0, paths0, stray)
	expect(mistake["kind"] == "mistake" and mistake["cells"] == [stray], "a stray first letter is pointed out")
	expect(entries0 == before, "pointing out a stray letter changes nothing")
	var real_start := int(paths0[0][0])
	expect(Hints.next_hint(level0, entries0, paths0, real_start)["kind"] == "reveal",
		"the first letter of a real word is not a mistake")

	# Pure: "Why?" gives one plain sentence for each kind of hint.
	expect(Hints.why(level0, entries0, paths0, mistake) == "That letter starts no word still to find on any straight line.",
		"a stray first letter gets the plain mistake sentence")
	for index in [0, 5, 179]:
		var level_w := Factory.make(index)
		var paths_w := Factory.reference_paths(index)
		var entries_w := Rules.blank(level_w)
		var reveal := Hints.next_hint(level_w, entries_w, paths_w)
		var why_text := Hints.why(level_w, entries_w, paths_w, reveal)
		var word := int(reveal["cells"][0])
		var word_text := str(level_w["words"][word])
		var first := int(paths_w[word][0])
		var second := int(paths_w[word][1])
		var dr := second / 6 - first / 6
		var dc := second % 6 - first % 6
		var way := "across" if dr == 0 else ("down" if dc == 0 else "on a slant")
		expect(why_text == "%s is the shortest word left. It starts with %s at row %d, column %d and runs %s." % [
			word_text, word_text.left(1), first / 6 + 1, first % 6 + 1, way],
			"shore %d: the Why sentence names the shortest word, its start and its direction (%s)" % [index + 1, why_text])
	var all_found := Rules.blank(level0)
	for i in range(all_found.size()):
		all_found[i] = 1
	expect(Hints.next_hint(level0, all_found, paths0)["kind"] == "none", "a finished shore has no hint")
	expect(Hints.why(level0, all_found, paths0, Hints.next_hint(level0, all_found, paths0)) == "Every word is found.",
		"a finished shore gets the all-found sentence")

	# Scene: nudge, reveal, undo, stray letter, solve note.
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.size = Vector2i(390, 844)
	root.add_child(scene)
	await _settle(6)
	var buttons := scene.find_children("*", "Button", true, false).filter(
		func(b: Button) -> bool: return b.text == "Hint")
	expect(buttons.size() == 1, "one Hint button")
	if buttons.size() == 1:
		var hint_button: Button = buttons[0]
		expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")
		var start: Array = scene.state["entries"].duplicate()
		hint_button.pressed.emit()
		expect(scene.state["entries"] == start, "first press only shows where to look")
		expect(scene.note.text.begins_with("Look along"), "first press explains where to look")
		hint_button.pressed.emit()
		var changed := 0
		for i in range(start.size()):
			if scene.state["entries"][i] != start[i]:
				changed += 1
		expect(changed == 1, "second press marks exactly one word found")
		expect(HintLog.used("0") == 1, "the reveal is counted")
		scene._undo()
		expect(scene.state["entries"] == start, "Undo takes the hint back")

		# A stray first letter is pointed out, and stays selected.
		scene.selected = stray
		var board_before: Array = scene.state["entries"].duplicate()
		hint_button.pressed.emit()
		expect(scene.note.text.contains("does not start"), "a stray first letter is pointed out in the message")
		expect(scene.selected == stray, "pointing out a stray letter does not clear it")
		expect(scene.state["entries"] == board_before, "a stray letter leaves the board alone")
		scene.selected = -1

		for i in range(20):
			if Rules.complete(scene.level, scene.state["entries"]):
				break
			hint_button.pressed.emit()
			hint_button.pressed.emit()
		expect(Rules.complete(scene.level, scene.state["entries"]), "pressing Hint can finish the shore")
		expect(scene.result.text.contains("Solved with"), "the solve message notes hints used")
		expect(hint_button.disabled, "Hint is off once the shore is solved")

		# Layout: the board fills the width without overflow at phone sizes.
		root.size = Vector2i(414, 896)
		await _settle(4)
		var cell: Control = scene.cells[0]
		expect(cell.custom_minimum_size.x >= 44.0, "letter cells stay at least 44 pt at 414 wide")
		expect(scene.board_area.get_global_rect().end.x <= 414.0 + 0.5, "the board stays inside 414 pt")
	scene.queue_free()
	await process_frame
	_clean()
	print("word search hint checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
