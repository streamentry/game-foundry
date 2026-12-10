extends SceneTree

const Rules = preload("res://scripts/rules.gd")
const SAVE = "user://tile_relay_v1.cfg"
const FORBIDDEN := ["streak", "lose", "hurry", "don't"]
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func spawn() -> Node:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	return scene

func discard(scene: Node) -> void:
	scene.queue_free()
	await process_frame

func test_names() -> void:
	var boards := Rules.load_boards()
	check(Rules.BOARD_NAMES.size() == 24, "24 board names")
	var seen := {}
	for name in Rules.BOARD_NAMES:
		check(not str(name).is_empty(), "board name not empty")
		check(str(name).length() <= 16, "board name at most 16 characters: " + str(name))
		check(not seen.has(name), "board names unique: " + str(name))
		seen[name] = true
	check(boards.size() == Rules.BOARD_NAMES.size(), "one name per board")
	check(Rules.board_name(0) == "First Light", "board_name(0)")
	check(Rules.board_name(24) == "First Light", "board_name wraps")
	check(Rules.board_name(-1) == "Last Ferry", "board_name wraps negative index")

func test_counts_and_marks() -> void:
	check(Rules.cleared_count({}, 24) == 0, "empty completed has zero cleared")
	var empty_marks := Rules.cleared_marks({}, 24)
	check(empty_marks.replace(" ", "") == "○".repeat(24), "empty marks are all open")
	check(empty_marks.count(" ") == 3, "empty marks have three block separators")
	var done := {"practice:0": true, "practice:5": true, "daily:3": true}
	check(Rules.cleared_count(done, 24) == 2, "two practice boards counted, daily ignored")
	var marks := Rules.cleared_marks(done, 24)
	check(marks.substr(0, 1) == "●", "board 0 mark is filled")
	check(marks.substr(1, 1) == "○", "board 1 mark is open")
	check(marks.substr(5, 1) == "●", "board 5 mark is filled")
	check(marks.substr(6, 1) == " ", "block separator after board 5")
	check(marks.substr(7, 1) == "○", "board 6 mark is open after separator")
	check(marks.count(" ") == 3, "marks string has three separators")
	check(marks.count("●") == 2, "two filled marks")

func test_milestones() -> void:
	check(not Rules.milestone_line(6).is_empty(), "milestone at 6")
	check(not Rules.milestone_line(12).is_empty(), "milestone at 12")
	check(not Rules.milestone_line(24).is_empty(), "milestone at 24")
	check(Rules.milestone_line(5).is_empty(), "no milestone at 5")
	for n in [6, 12, 24]:
		var text := Rules.milestone_line(n).to_lower()
		for word in FORBIDDEN:
			check(not text.contains(word), "milestone free of pressure word: " + word)

func test_challenge() -> void:
	var boards := Rules.load_boards()
	var first_line: String = Rules.challenge(boards[0]).split("\n")[0]
	check(first_line.contains("First Light"), "challenge names the board")
	check(first_line.contains("Board 01"), "challenge keeps board number")

func test_scene() -> void:
	clear_save()
	var scene = await spawn()
	check(scene.caption.text.contains(Rules.board_name(0)), "caption shows board name")
	check(scene.journey.text.contains("0 of 24 cleared"), "journey starts at zero")
	var width: float = scene.strip.get_combined_minimum_size().x
	check(width <= 347.0, "drawn strip fits 375 px width minus margins (got %s)" % str(width))
	check(scene.strip.cleared.size() == 24 and not scene.strip.cleared.has(true), "strip has 24 open marks")
	check(scene.strip.mouse_filter == Control.MOUSE_FILTER_IGNORE, "strip ignores taps")
	scene.open_board(10)
	for i in range(5):
		scene.completed["practice:%d" % i] = true
	scene.refresh()
	check(scene.journey.text.contains("5 of 24 cleared"), "journey counts five before the final board")
	for move in scene.boards[10]["solution"]:
		scene.tap(int(move[0]))
		scene.tap(int(move[1]))
	check(scene.grid.count(0) == 36, "board 10 cleared")
	check(scene.status.text.contains("Six boards cleared"), "milestone appended at six")
	check(scene.status.text.begins_with("All clear."), "all-clear text stays first")
	check(scene.journey.text.contains("6 of 24 cleared"), "journey shows six cleared")
	check(scene.strip.cleared.count(true) == 6 and scene.strip.cleared[10], "strip fills six marks including board 11")
	await discard(scene)
	clear_save()

func run() -> void:
	test_names()
	test_counts_and_marks()
	test_milestones()
	test_challenge()
	await test_scene()
	clear_save()
	print("journey checks=%d failed=%d" % [checks, failures])
	if failures == 0:
		print("PASS journey names, cleared strip, milestones")
	quit(1 if failures > 0 else 0)
