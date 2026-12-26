extends SceneTree
## Journey chapters (L9): one name per ten boards, distinct short names, the chapter line in the Menu
## on journey boards (Today's board while it is open), and the chapter-complete note on the solve line.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Rules = preload("res://scripts/rules.gd")
const Chapters = preload("res://scripts/chapters.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var watchdog := create_timer(55.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: chapters watchdog, the test did not finish")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()


func _check_names(count: int, total: int) -> void:
	expect(Chapters.NAMES.size() == total, "one chapter name per ten boards (%d names)" % total)
	var seen: Dictionary = {}
	for item in Chapters.NAMES:
		var text: String = str(item)
		expect(not text.strip_edges().is_empty(), "chapter name is not empty")
		expect(text.length() <= 20, "chapter name is at most 20 characters: " + text)
		expect(text.split(" ", false).size() <= 3, "chapter name is at most 3 words: " + text)
		expect(not seen.has(text), "chapter names are distinct: " + text)
		seen[text] = true
	var names: Array = Chapters.NAMES
	expect(Chapters.line(1, count) == "Chapter 1 of %d · %s" % [total, names[0]], "line for board 1 names the first chapter")
	expect(Chapters.line(10, count) == "Chapter 1 of %d · %s" % [total, names[0]], "line for board 10 is still the first chapter")
	expect(Chapters.line(11, count) == "Chapter 2 of %d · %s" % [total, names[1]], "line for board 11 starts the second chapter")
	expect(Chapters.line(count, count) == "Chapter %d of %d · %s" % [total, total, names[total - 1]], "line for the last board names the last chapter")
	var wrong_last := 0
	for board in range(1, count + 1):
		var expected_last: bool = board % Chapters.SIZE == 0 or board == count
		if Chapters.is_last_in_chapter(board, count) != expected_last:
			wrong_last += 1
	expect(wrong_last == 0, "is_last_in_chapter is true only on boards 10, 20, ... and %d" % count)


func _run() -> void:
	_clean()
	var count: int = Factory.COUNT
	_check_names(count, ceili(float(count) / float(Chapters.SIZE)))

	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var sheets = app.sheets
	var board_no: int = int(app.state["level"]) + 1
	var line: String = Chapters.line(board_no, count)
	expect(sheets.chapter_label.text == line, "the Menu shows the chapter line on a journey board (got %s)" % sheets.chapter_label.text)
	expect(sheets.chapter_label.get_theme_font_size("font_size") >= 16, "the chapter label is at least 16 px")

	sheets.daily_button.pressed.emit()
	await process_frame
	expect(sheets.chapter_label.text == "Today's board", "the chapter line reads Today's board while it is open (got %s)" % sheets.chapter_label.text)
	sheets.daily_button.pressed.emit()
	await process_frame
	expect(sheets.chapter_label.text == line, "the chapter line returns after Back to my boards")

	# Board 9 is the last of nothing: its solve line has no chapter note.
	Progress.set_level(app.state, 8)
	app._load_level()
	for word in Factory.reference_solution(8):
		app.qa_climb(word)
	expect(Rules.complete(app.level, app.state["path"]), "board 9 is solved through the moves")
	expect(not app.solve_label.text.contains("Chapter complete"), "board 9 does not finish a chapter")

	# Solving board 10 finishes the first chapter and says so on the solve line.
	Progress.set_level(app.state, 9)
	app._load_level()
	for word in Factory.reference_solution(9):
		app.qa_climb(word)
	expect(Rules.complete(app.level, app.state["path"]), "board 10 is solved through the moves")
	expect(app.solve_label.text.contains("Chapter complete: %s." % Chapters.NAMES[0]),
		"solving board 10 names the finished chapter (got %s)" % app.solve_label.text)

	_clean()
	app.queue_free()
	await process_frame
	print("chapters checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
