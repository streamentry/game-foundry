extends SceneTree
## Journey chapters (QA pass 2, L9): the names, the chapter line, the last board of each
## chapter, the label on the real scene (hidden on today's board), and the chapter-complete
## note on the solve message.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const SCENE_PATH := "res://scenes/main.tscn"
const WATCHDOG_SECONDS := 60.0
const NAME_MAX_CHARS := 20
const NAME_MAX_WORDS := 3
const LAST_BOARD_STEP := 10
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(WATCHDOG_SECONDS)
	watchdog.timeout.connect(func() -> void:
		push_error("chapters watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _open_scene() -> Node:
	var scene: Node = load(SCENE_PATH).instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame
	return scene


## Solves the board the way a player does: one tap per lamp, two per cross note.
func _solve_through_taps(scene: Node, level_index: int) -> void:
	var answer: Array = Factory.reference_solution(level_index)
	for i in range(answer.size()):
		if int(answer[i]) == 3:
			continue
		for k in range(int(answer[i])):
			scene._tap(i)


func _check_names() -> void:
	var count: int = Factory.COUNT
	var names: Array = Chapters.NAMES
	expect(names.size() == (count + Chapters.SIZE - 1) / Chapters.SIZE,
		"there is one chapter name per ten boards (ceil(COUNT / 10))")
	var seen := {}
	for name in names:
		var text: String = str(name)
		expect(text.strip_edges() != "", "a chapter name is not empty")
		expect(text.length() <= NAME_MAX_CHARS, "chapter name fits in %d characters: %s" % [NAME_MAX_CHARS, text])
		expect(text.split(" ", false).size() <= NAME_MAX_WORDS, "chapter name has at most %d words: %s" % [NAME_MAX_WORDS, text])
		expect(not seen.has(text), "chapter names are distinct: %s" % text)
		seen[text] = true


func _check_helpers() -> void:
	var count: int = Factory.COUNT
	expect(Chapters.line(1, count) == "Chapter 1 of 10 · " + Chapters.NAMES[0], "line() for board 1")
	expect(Chapters.line(10, count) == "Chapter 1 of 10 · " + Chapters.NAMES[0], "line() for board 10")
	expect(Chapters.line(11, count) == "Chapter 2 of 10 · " + Chapters.NAMES[1], "line() for board 11")
	expect(Chapters.line(count, count) == "Chapter 10 of 10 · " + Chapters.NAMES[9], "line() for the last board")
	for board in range(LAST_BOARD_STEP, count + 1, LAST_BOARD_STEP):
		expect(Chapters.is_last_in_chapter(board, count), "board %d ends a chapter" % board)
	expect(Chapters.is_last_in_chapter(count, count), "the last board ends a chapter")
	expect(not Chapters.is_last_in_chapter(1, count), "board 1 does not end a chapter")
	expect(not Chapters.is_last_in_chapter(11, count), "board 11 does not end a chapter")


## Journey board 10 is solved on the real scene; the note says the chapter is complete.
func _check_scene() -> void:
	var scene: Node = await _open_scene()
	expect(scene.chapter_label.visible, "the chapter label shows on the journey")
	expect(scene.chapter_label.text.begins_with(Chapters.line(1, Factory.COUNT)), "the journey label shows board 1's chapter line first")

	scene.daily_button.pressed.emit()
	expect(scene.chapter_label.text.find("Chapter") == -1,
		"the chapter part is hidden while today's board is open")
	scene.daily_button.pressed.emit()
	expect(scene.chapter_label.visible, "the chapter label returns after Back to my boards")

	_solve_through_taps(scene, 0)
	expect(scene.status_label.text.find("Chapter complete") == -1, "board 1 does not complete a chapter")
	scene.state["unlocked"] = Factory.COUNT
	for step in range(LAST_BOARD_STEP - 1):
		scene._next()
	expect(int(scene.state["level"]) == LAST_BOARD_STEP - 1, "navigation reaches board 10")
	expect(scene.chapter_label.text.begins_with(Chapters.line(LAST_BOARD_STEP, Factory.COUNT)),
		"the label shows board 10's chapter line")
	_solve_through_taps(scene, LAST_BOARD_STEP - 1)
	var note := "Chapter complete: %s." % Chapters.NAMES[0]
	expect(scene.status_label.text.find(note) != -1, "solving board 10 says \"%s\"" % note)
	await process_frame
	scene.queue_free()
	await process_frame


func _run() -> void:
	_clean()
	Progress.save(Progress.fresh())
	_check_names()
	_check_helpers()
	await _check_scene()
	_clean()
	print("chapters checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
