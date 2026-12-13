extends SceneTree
## First-board coach (idea 3). Pure step rules in coach.gd, then the coach on the real scene:
## the first tap teaches the first move, the found word says "Found! Keep going.", the
## finished coach is saved beside reduced_motion, a reload shows no coach, and an old
## settings file with only reduced_motion still loads.
const Coach = preload("res://scripts/coach.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const SETTINGS_PATH := "user://settings.json"
const FIRST_TEXT := "Tap a word's first letter."
const LAST_TEXT := "Now tap its last letter."
const FOUND_TEXT := "Found! Keep going."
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
		push_error("coach watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	DailyBoard.clear_all()
	HintLog.clear_all()
	for path in [Progress.FILE_PATH, SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _start() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(6):
		await process_frame
	return scene


func _close(scene: Node) -> void:
	scene.queue_free()
	await process_frame


func _settings() -> Dictionary:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _write_settings(text: String) -> void:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _pure() -> void:
	expect(Coach.start(0, false, false) == Coach.FIRST, "board 1 starts the coach")
	expect(Coach.start(0, true, false) == Coach.OFF, "a daily board never starts the coach")
	expect(Coach.start(1, false, false) == Coach.OFF, "later boards never start the coach")
	expect(Coach.start(0, false, true) == Coach.OFF, "a finished coach stays off")
	expect(Coach.after_tap(Coach.FIRST, true, false) == Coach.LAST, "a first-letter tap moves to last")
	expect(Coach.after_tap(Coach.LAST, false, false) == Coach.FIRST, "a pair with no word goes back to first")
	expect(Coach.after_tap(Coach.LAST, false, true) == Coach.LAST, "a found pair waits for after_found")
	expect(Coach.after_tap(Coach.OFF, true, false) == Coach.OFF, "a tap with the coach off changes nothing")
	expect(Coach.after_found(Coach.LAST) == Coach.FOUND, "a found word from last moves to found")
	expect(Coach.after_found(Coach.FIRST) == Coach.FOUND, "a found word from first moves to found")
	expect(Coach.after_found(Coach.OFF) == Coach.OFF, "a found word with the coach off changes nothing")
	expect(Coach.after_next_action(Coach.FOUND) == Coach.OFF, "the next action clears the found line")
	expect(Coach.after_next_action(Coach.LAST) == Coach.LAST, "the next action leaves a step in progress")
	expect(Coach.text(Coach.FIRST) == FIRST_TEXT, "first step text")
	expect(Coach.text(Coach.LAST) == LAST_TEXT, "last step text")
	expect(Coach.text(Coach.FOUND) == FOUND_TEXT, "found step text")
	expect(Coach.text(Coach.OFF) == "", "no text when off")
	expect(Coach.pulse_cell(["ABCD", "XY", "QQ"], [[4, 7], [10, 11], [20, 21]]) == 10,
		"the pulse goes to the first letter of the shortest word (first in list on a tie)")
	expect(Coach.pulse_cell([], []) == -1, "no words, no pulse cell")


func _run() -> void:
	_clean()
	_pure()
	root.size = Vector2i(414, 896)

	var scene := await _start()
	expect(scene.level["words"].size() == 3, "board 1 has three words")
	expect(scene.coach_step == Coach.FIRST, "a fresh board 1 starts the coach")
	expect(scene.note.visible and scene.note.text == FIRST_TEXT, "the coach asks for a first letter")
	expect(not scene.coach_done, "the coach is not finished on a fresh start")

	var ends: Array = scene.word_ends[0]
	scene._tap(int(ends[0]))
	expect(scene.note.text == LAST_TEXT, "a first-letter tap asks for the last letter")
	scene._tap(int(ends[1]))
	expect(int(scene.state["entries"][0]) == 1, "the coached pair finds word 1")
	expect(scene.note.text == FOUND_TEXT, "the found word says two more to go")
	expect(scene.coach_done and scene.coach_step == Coach.FOUND, "the coach reaches found and is marked done")

	var saved := _settings()
	expect(saved.get("coach_done", false) == true, "coach_done is saved as true")
	expect(saved.has("reduced_motion"), "the reduced_motion key is still saved")
	expect(saved.get("reduced_motion", true) == false, "reduced motion stays off after the coach saves")

	# A reload shows no coach on board 1 any more.
	await _close(scene)
	scene = await _start()
	expect(scene.coach_step == Coach.OFF, "a reload does not restart the coach")
	expect(not (scene.note.visible and scene.note.text in [FIRST_TEXT, LAST_TEXT, FOUND_TEXT]),
		"no coach text on reload of board 1")
	await _close(scene)

	# An old settings file holding only reduced_motion still loads.
	_clean()
	_write_settings("{\"reduced_motion\": true}")
	scene = await _start()
	expect(scene.motion.reduced_motion, "an old settings file keeps reduced motion on")
	expect(not scene.coach_done and scene.coach_step == Coach.FIRST,
		"an old settings file without coach_done still coaches board 1")
	await _close(scene)

	_clean()
	print("coach checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
