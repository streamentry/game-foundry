extends SceneTree
## Today's board survives closing the app (QA pass 2, G7) on the real scene: an open
## daily board comes back with the same entries after a restart, Back to my boards
## opens the journey, Today's board returns the same entries, a save for another date
## is ignored, and the journey save never changes.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const SCENE_PATH := "res://scenes/main.tscn"
const WATCHDOG_SECONDS := 60.0
const OTHER_DATE := "2000-01-01"
const LAMPS_TO_PLACE := 2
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
		push_error("daily resume watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Entries as plain ints, so a board read back from JSON compares equal.
func _ints(values: Array) -> Array:
	var out: Array = []
	for v in values:
		out.append(int(v))
	return out


func _open_scene() -> Node:
	var scene: Node = load(SCENE_PATH).instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame
	return scene


func _close_scene(scene: Node) -> void:
	scene.queue_free()
	await process_frame
	await process_frame


## Two real lamp taps through the game's own tap function, on squares the reference
## answer marks as lamps, so each tap is a legal move.
func _place_lamps(scene: Node, level_index: int) -> void:
	var answer: Array = Factory.reference_solution(level_index)
	var placed := 0
	for i in range(answer.size()):
		if placed == LAMPS_TO_PLACE:
			break
		if int(answer[i]) == 1:
			scene._tap(i)
			placed += 1


func _run() -> void:
	_clean()
	Progress.save(Progress.fresh())
	var journey_before: Dictionary = Progress.load_saved()
	var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

	# First session: open today's board and make two real moves.
	var scene: Node = await _open_scene()
	scene.daily_button.pressed.emit()
	expect(int(scene.state["level"]) == today_index, "today's board is open before the restart")
	_place_lamps(scene, today_index)
	var entries: Array = _ints(scene.state["entries"])
	expect(Rules.lamps(entries).size() == LAMPS_TO_PLACE, "two lamps are placed on today's board")
	expect(DailyBoard.was_open(Daily.today()), "the open board is saved for today")
	expect(_ints(DailyBoard.state_for(Daily.today()).get("entries", [])) == entries,
		"the saved board has the same entries")
	expect(Progress.load_saved() == journey_before, "the journey save is unchanged by daily moves")
	await _close_scene(scene)

	# Second session: the app opens today's board by itself with the same entries.
	scene = await _open_scene()
	expect(not scene.journey_state.is_empty(), "closing mid-daily reopens today's board")
	expect(int(scene.state["level"]) == today_index, "the reopened board is today's index")
	expect(_ints(scene.state["entries"]) == entries, "the reopened board has the same entries")
	expect(int(scene.state["unlocked"]) == int(journey_before["unlocked"]),
		"the reopened board keeps the journey's unlocked count")
	expect(scene.heading.text.begins_with("TODAY'S BOARD"), "the heading says Today's board")
	expect(Progress.load_saved() == journey_before, "the journey save is unchanged after reopening")

	# Back to my boards: the journey opens and today's board is saved as closed.
	scene.daily_button.pressed.emit()
	expect(scene.journey_state.is_empty(), "Back to my boards leaves today's board")
	expect(int(scene.state["level"]) == int(journey_before["level"]), "Back to my boards opens the journey")
	expect(not DailyBoard.was_open(Daily.today()), "leaving saves today's board as closed")
	await _close_scene(scene)

	# Third session: a closed board does not reopen, and Today's board brings back the entries.
	scene = await _open_scene()
	expect(scene.journey_state.is_empty(), "a restart after Back to my boards opens the journey")
	expect(int(scene.state["level"]) == int(journey_before["level"]), "the journey board is the same after restart")
	scene.daily_button.pressed.emit()
	expect(_ints(scene.state["entries"]) == entries, "Today's board returns the same entries")
	await _close_scene(scene)

	# A saved board for another date is ignored: today's board starts fresh.
	var other_state: Dictionary = {"version": Progress.VERSION, "level": today_index,
		"unlocked": Factory.COUNT, "entries": entries}
	DailyBoard.save(OTHER_DATE, true, other_state)
	expect(not DailyBoard.was_open(Daily.today()), "a board saved for another date is not open today")
	expect(DailyBoard.state_for(Daily.today()).is_empty(), "a board saved for another date is not returned today")
	scene = await _open_scene()
	expect(scene.journey_state.is_empty(), "another date's board does not reopen on start")
	scene.daily_button.pressed.emit()
	expect(Rules.lamps(scene.state["entries"]).is_empty(), "today's board starts fresh when only another date was saved")
	await _close_scene(scene)

	_clean()
	print("daily resume checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
