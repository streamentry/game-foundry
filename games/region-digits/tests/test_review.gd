extends SceneTree
# Review gate wiring, run headless on the real play screen. A board that turns solved counts once as a
# completed round in the gate's own file, and an unsolved board counts nothing. Rounds on three local days
# make the gate ready. This desktop run has no native review channel, so the gate never spends its one
# attempt and no request is made here. Reserving the attempt and the native request are checked on a
# device, which is not done in this run.

const MainScene := preload("res://scenes/main.tscn")
const ProgressStore := preload("res://scripts/play/progress_store.gd")
const ReviewBridge := preload("res://scripts/foundry/review_bridge.gd")
const PlayState := preload("res://scripts/play/play_state.gd")

const GATE_PATH := "user://review_test_gate.json"

var _checks := 0
var _failures := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(FileAccess.file_exists("res://scripts/foundry/review_gate.gd"), "the review gate is vendored")
	_check(FileAccess.file_exists("res://scripts/foundry/review_bridge.gd"), "the review bridge is vendored")
	_check(FileAccess.file_exists("res://addons/foundry_review/plugin.cfg"), "the native review add-on is vendored")
	_check(FileAccess.get_file_as_string("res://project.godot").contains("foundry_review/plugin.cfg"),
		"the review add-on is enabled in project.godot")

	_reset()
	_check(_gate().is_empty(), "a fresh install has no gate record")

	# Unsolved work records nothing: one digit into one blank square of a fresh board.
	var screen = _open_screen()
	var state: PlayState = screen.play_state()
	var blank := _first_blank(state)
	_check(blank >= 0, "the first board has a blank square")
	screen.tap_cell(blank)
	screen.press_digit(_other_digit(int(state.puzzle["solution"][blank])))
	_check(not state.is_solved(), "one wrong digit leaves the board unsolved")
	_check(_gate().is_empty(), "an unsolved board records no round")
	_discard(screen)

	# One solved board on a fresh gate: one round, one day, no attempt.
	_reset()
	screen = _open_screen()
	_solve_board(screen)
	var data := _gate()
	_check(int(data.get("count", -1)) == 1 and int(data.get("days", -1)) == 1,
		"a solved board counts as one round on one local day")
	_check(int(data.get("release", -1)) == 0 and int(data.get("attempt_day", -1)) == 0,
		"one day of rounds does not reserve a review attempt")
	_discard(screen)

	# A saved solved board opened again is not a new round.
	screen = _open_screen()
	_check(int(_gate().get("count", -1)) == 1, "reopening a solved board leaves the round count alone")
	_discard(screen)

	# Third local day: the solve that completes the third day reserves the one attempt at the pause.
	var today := ReviewBridge.local_day_ordinal()
	_reset()
	_write_gate({"count": 2, "days": 2, "day": today - 1, "attempt_day": 0, "release": 0})
	screen = _open_screen()
	_solve_board(screen)
	data = _gate()
	_check(int(data.get("count", -1)) == 3 and int(data.get("days", -1)) == 3 and int(data.get("day", -1)) == today,
		"a completed round on a third local day makes the gate ready")
	# This desktop run has no native review channel, so the gate never spends its one attempt here.
	_check(int(data.get("release", -1)) == 0 and int(data.get("attempt_day", -1)) == 0,
		"a channel without the native review API does not spend the attempt")
	_discard(screen)

	# Help sheet open at the solve: the round is recorded and the pending request is used up without an attempt.
	_reset()
	_write_gate({"count": 2, "days": 2, "day": today - 1, "attempt_day": 0, "release": 0})
	screen = _open_screen()
	screen.open_help()
	_solve_board(screen)
	data = _gate()
	_check(int(data.get("count", -1)) == 3 and int(data.get("days", -1)) == 3,
		"a round solved with help open is still recorded")
	_discard(screen)

	_reset()
	print("SUMMARY test_review: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(1 if _failures > 0 else 0)


func _open_screen():
	var screen = MainScene.instantiate()
	screen.review_storage_path = GATE_PATH
	root.add_child(screen)
	return screen


func _discard(screen) -> void:
	root.remove_child(screen)
	screen.free()


func _first_blank(state: PlayState) -> int:
	for i in range(state.cell_count()):
		if not state.is_given(i):
			return i
	return -1


func _other_digit(answer: int) -> int:
	return 1 if answer != 1 else 2


func _solve_board(screen) -> void:
	var state: PlayState = screen.play_state()
	for i in range(state.cell_count()):
		if state.is_given(i) or int(state.values[i]) != 0:
			continue
		screen.tap_cell(i)
		screen.press_digit(int(state.puzzle["solution"][i]))


func _gate() -> Dictionary:
	if not FileAccess.file_exists(GATE_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(GATE_PATH))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _write_gate(record: Dictionary) -> void:
	var handle := FileAccess.open(GATE_PATH, FileAccess.WRITE)
	handle.store_string(JSON.stringify(record))
	handle.close()


func _reset() -> void:
	for path in [GATE_PATH, ProgressStore.PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
