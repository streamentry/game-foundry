extends SceneTree
## Today's board survives closing the app (QA checklist G7), on the real scene: a
## half-finished daily board reopens with the same marks after a restart; the journey
## save is unchanged by it; Back to my boards leaves the daily board closed on restart;
## Today's board resumes the same marks when pressed again; a saved board for another
## date is ignored.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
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
		push_error("daily resume watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	if FileAccess.file_exists("user://settings.json"):  # tap mode starts as Cycle
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.json"))


## JSON reads numbers back as floats; compare the cell values as ints.
func _ints(values: Array) -> Array:
	var out: Array = []
	for value in values:
		out.append(int(value))
	return out


## Brings up a fresh copy of the real scene and lets it settle.
func _open_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame
	return scene


func _close_scene(scene: Node) -> void:
	scene.queue_free()
	await process_frame
	await process_frame


## Two filled cells through the game's own tap path.
func _make_two_moves(scene: Node, level_index: int) -> void:
	var answer: Array = Factory.reference_solution(level_index)
	var made: int = 0
	for i in range(answer.size()):
		if made == 2:
			break
		if int(answer[i]) == 1 and int(scene._entries()[i]) == 0:
			scene._tap(i)
			made += 1


func _run() -> void:
	_clean()
	var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

	# Open today's board, make two moves, then close the app.
	var scene: Node = await _open_scene()
	expect(not DailyBoard.was_open(Daily.today()), "nothing is saved as open on a clean start")
	expect(not scene._in_daily(), "a clean start opens the journey")
	var journey_unlocked: int = int(scene.state["unlocked"])
	scene.daily_button.pressed.emit()
	expect(scene._in_daily(), "Today's board opens")
	expect(DailyBoard.was_open(Daily.today()), "entering today's board saves it as open")
	_make_two_moves(scene, today_index)
	var entries_before: Array = scene._entries().duplicate(true)
	var marked: int = 0
	for value in entries_before:
		if int(value) != 0:
			marked += 1
	expect(marked == 2, "two marks were made on today's board")
	expect(_ints(DailyBoard.state_for(Daily.today())["entries"]) == entries_before,
		"the marks are saved for today")
	var journey_after_moves: Dictionary = Progress.load_saved().duplicate(true)
	expect(int(journey_after_moves["level"]) == 0, "the journey save still points at journey board 1")
	await _close_scene(scene)

	# Restart: today's board reopens with the same marks.
	scene = await _open_scene()
	expect(scene._in_daily(), "a restart reopens today's board")
	expect(int(scene._board_index()) == today_index, "the reopened board is today's index")
	expect(scene._entries() == entries_before, "the reopened board has the same marks")
	expect(Progress.load_saved() == journey_after_moves, "the journey save is unchanged by the daily board")
	expect(int(scene.state["unlocked"]) == journey_unlocked, "the reopened daily board keeps the journey's unlocked count")

	# Back to my boards: the journey opens on the next restart.
	scene.daily_button.pressed.emit()
	expect(not scene._in_daily(), "Back to my boards returns to the journey")
	expect(not DailyBoard.was_open(Daily.today()), "leaving saves today's board as closed")
	await _close_scene(scene)

	scene = await _open_scene()
	expect(not scene._in_daily(), "a restart after Back to my boards opens the journey")
	expect(int(scene.state["level"]) == 0, "the journey opens on journey board 1")

	# Today's board again: the same marks come back.
	scene.daily_button.pressed.emit()
	expect(scene._in_daily(), "Today's board opens again")
	expect(scene._entries() == entries_before, "Today's board resumes the same marks")
	await _close_scene(scene)

	# A saved board for another date is ignored.
	var other_board: Dictionary = Factory.make(today_index)
	var other_entries: Array = Rules.blank(other_board)
	var placed: int = 0
	var answer: Array = Factory.reference_solution(today_index)
	for i in range(answer.size()):
		if placed == 2:
			break
		if int(answer[i]) == 1:
			other_entries[i] = 1
			placed += 1
	var other_state: Dictionary = {"version": 1, "level": today_index, "unlocked": 1, "entries": other_entries}
	expect(DailyBoard.save("2000-01-01", true, other_state), "a board for another date can be written")
	expect(DailyBoard.state_for(Daily.today()).is_empty(), "a board saved for another date is not today's")
	expect(not DailyBoard.was_open(Daily.today()), "a board saved for another date does not reopen today")
	scene = await _open_scene()
	expect(not scene._in_daily(), "another date's board does not reopen on start")
	scene.daily_button.pressed.emit()
	expect(scene._entries() == Rules.blank(other_board),
		"today's board starts fresh when only another date was saved")
	await _close_scene(scene)

	DailyBoard.clear_all()
	_clean()
	print("daily resume checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
