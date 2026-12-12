extends SceneTree
## Themed chapters (QA checklist L9): the names, the chapter line on the real scene, and
## that today's board hides the chapter line.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Rules = preload("res://scripts/rules.gd")
const Chapters = preload("res://scripts/chapters.gd")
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
		push_error("chapters watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in range(frames):
		await process_frame


func _cleanup() -> void:
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _find_button(node: Node, text: String) -> Button:
	for item in node.find_children("*", "Button", true, false):
		var button := item as Button
		if button.is_visible_in_tree() and button.text == text:
			return button
	return null


func _run() -> void:
	_cleanup()
	var count: int = Factory.COUNT
	var names: Array = Chapters.NAMES
	expect(names.size() == ceili(float(count) / Chapters.SIZE), "one name per chapter of ten")
	var seen: Dictionary = {}
	for name in names:
		var text: String = str(name)
		expect(text.strip_edges() != "", "chapter name is not empty")
		expect(text.length() <= 20, "chapter name is 20 characters or fewer: %s" % text)
		expect(text.split(" ").size() <= 3, "chapter name is 1 to 3 words: %s" % text)
		expect(not seen.has(text), "chapter names are distinct: %s" % text)
		seen[text] = true

	expect(Chapters.line(1, count) == "Chapter 1 of 10 · Front Hall", "line for board 1")
	expect(Chapters.line(10, count) == "Chapter 1 of 10 · Front Hall", "line for board 10")
	expect(Chapters.line(11, count) == "Chapter 2 of 10 · Morning Kitchen", "line for board 11")
	expect(Chapters.line(count, count) == "Chapter 10 of 10 · Quiet Bedroom", "line for the final board")
	for board in range(10, count + 1, 10):
		expect(Chapters.is_last_in_chapter(board, count), "board %d ends a chapter" % board)
	expect(Chapters.is_last_in_chapter(count, count), "the final board ends a chapter")
	for board in [1, 9, 11, 55, 99]:
		expect(not Chapters.is_last_in_chapter(board, count), "board %d does not end a chapter" % board)

	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	var board: int = int(scene.state["level"]) + 1
	expect(scene.chapter_label.visible, "chapter line is shown on a journey board")
	expect(scene.chapter_label.text.contains(Chapters.line(board, count)),
		"chapter label shows the journey chapter line: %s" % scene.chapter_label.text)

	_find_button(scene, "Today's board").pressed.emit()
	await _settle(2)
	expect(not scene.chapter_label.text.contains(Chapters.line(board, count)),
		"chapter line is absent while today's board is open")

	_find_button(scene, "Back to my boards").pressed.emit()
	await _settle(2)
	expect(scene.chapter_label.visible and scene.chapter_label.text.contains(Chapters.line(board, count)),
		"chapter line returns with the journey")

	expect(Chapters.house_line(0, count) == "House plan: 0 of 10 rooms finished. Front Hall: 0 of 10 boards.",
		"house plan at the start: %s" % Chapters.house_line(0, count))
	expect(Chapters.house_line(13, count) == "House plan: 1 of 10 rooms finished. Morning Kitchen: 3 of 10 boards.",
		"house plan mid-chapter: %s" % Chapters.house_line(13, count))
	var at_ten: String = Chapters.house_line(10, count)
	expect(at_ten.contains("1 of 10 rooms") and at_ten.contains("Morning Kitchen: 0 of 10"),
		"house plan after the first room: %s" % at_ten)
	var at_ninety_nine: String = Chapters.house_line(99, count)
	expect(at_ninety_nine.contains("9 of 10 rooms") and at_ninety_nine.contains("Quiet Bedroom: 9 of 10"),
		"house plan before the last board: %s" % at_ninety_nine)
	expect(Chapters.house_line(100, count) == "Every room is finished.", "house plan when every board is solved")
	expect(Chapters.house_line(-5, count) == "House plan: 0 of 10 rooms finished. Front Hall: 0 of 10 boards.",
		"house plan with a negative count does not crash")
	expect(Chapters.house_line(150, count) == "Every room is finished.", "house plan above the count does not crash")

	# Solving the tenth board names the finished chapter in the solve message.
	Progress.set_level(scene.state, 9)
	scene._load_level()
	await _settle(2)
	var answer: Array = Factory.reference_solution(9)
	for p in range(answer.size()):
		if int(scene._entries()[p]) == 0:
			scene._tap(p)
			scene._enter(int(answer[p]))
	await _settle(2)
	expect(Rules.complete(scene.level, scene._entries()), "board 10 is solved through the game")
	expect(scene.status_label.text.contains("Chapter complete: Front Hall."),
		"solving board 10 names the chapter: %s" % scene.status_label.text)

	scene.queue_free()
	await _settle(2)
	_cleanup()
	print("chapters checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
