extends SceneTree
## Text budget (AGENTS play-first gate): with the "?" help sheet closed, the play
## screen at 414 x 896 shows at most 16 words of instruction text, on board 1 and on
## board 5. Not counted: the title, the board label, the clue counts, the status line,
## the help sheet, the daily status line, the chapter and badge lines (progress and
## status that change with play), and anything below the action row. The first-board
## coach card counts as instruction text. Also checks
## that exactly one visible "Help" button exists and is at least 44 x 44 pt.
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const BUDGET := 16
const MIN_PT := 44.0
const TITLE := "Nonogram Canvas"
var checks: int = 0
var failures: int = 0
var _word_rx := RegEx.create_from_string("[A-Za-z0-9]")


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("text budget watchdog")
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


func _words(text: String) -> int:
	var count := 0
	for token in text.split(" ", false):
		if _word_rx.search(token) != null:
			count += 1
	return count


## Instruction words in visible labels, and the chapter line words counted separately.
func _budget(scene: Node) -> Dictionary:
	var excluded: Array = [scene.heading, scene.status_label, scene.daily_label, scene.chapter_label, scene.badge_label]
	var actions: Control = scene.hint_button.get_parent()
	var limit_y: float = actions.get_global_rect().end.y
	var instruction := 0
	var chapter := 0
	for node in scene.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text.strip_edges() == "" or label.text == TITLE:
			continue
		if scene.help_panel.is_ancestor_of(label):
			continue
		if label.get_global_rect().position.y >= limit_y:
			continue
		if excluded.has(label):
			if label == scene.chapter_label:
				chapter += _words(label.text)
			continue
		instruction += _words(label.text)
	return {"instruction": instruction, "chapter": chapter}


func _help_buttons(scene: Node) -> Array:
	var out: Array = []
	for node in scene.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and b.accessibility_name == "Help":
			out.append(b)
	return out


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(6)

	expect(not scene.help_panel.visible, "the help sheet is closed on load")
	var helps := _help_buttons(scene)
	expect(helps.size() == 1, "exactly one visible Help button (found %d)" % helps.size())
	if helps.size() == 1:
		var box: Vector2 = (helps[0] as Control).size
		expect(box.x >= MIN_PT and box.y >= MIN_PT, "the Help button is at least 44 x 44 pt (%dx%d)" % [int(box.x), int(box.y)])

	var board1 := _budget(scene)
	expect(board1["instruction"] <= BUDGET,
		"board 1 instruction text is within %d words (%d)" % [BUDGET, board1["instruction"]])

	scene.state["level"] = 4
	scene._load_level()
	await _settle(4)
	var board5 := _budget(scene)
	expect(board5["instruction"] <= BUDGET,
		"board 5 instruction text is within %d words (%d)" % [BUDGET, board5["instruction"]])

	print("TEXT BUDGET board1=%d board5=%d" % [board1["instruction"], board5["instruction"]])
	print("text budget chapter line (progress, not counted) board1=%d board5=%d" % [board1["chapter"], board5["chapter"]])
	scene.queue_free()
	await process_frame
	_clean()
	print("text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
