extends SceneTree
## Today's Daily Five survives closing the app (QA checklist G7). The round in progress keeps
## its placed line across a restart, the journey save is never changed by the daily set, leaving
## the daily set closes it, and a saved line for another day or round is ignored.
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Model = preload("res://scripts/game_state.gd")
const Save = preload("res://scripts/local_store.gd")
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
	for path in [Save.SAVE_PATH, Save.SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _new_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


func _settle() -> void:
	for i in range(4):
		await process_frame


func _free(scene: Node) -> void:
	scene.queue_free()
	await process_frame


## The journey part of the save: level position and best errors. Daily play must not change it.
func _journey(day: String) -> Array:
	var saved: Dictionary = Save.read(Model.fresh(day, 1))
	return [saved["level_index"], saved["level_best"], saved["unlocked_hint"] if saved.has("unlocked_hint") else 0]


func _run() -> void:
	_clean()
	var scene: Node = _new_scene()
	await _settle()
	var day: String = scene._today_utc()
	var journey_before: Array = _journey(day)

	# First session: open today's Daily Five and place the line with the game's own moves.
	scene._switch_mode("daily")
	expect(scene.state["mode"] == "daily", "Daily Five opens")
	scene._move(0.03)
	scene._rotate(10.0)
	expect(absf(scene.board.offset - 0.03) < 0.0001 and absf(scene.board.angle_degrees - 10.0) < 0.0001,
		"two real moves placed the line (got angle %s, offset %s)" % [scene.board.angle_degrees, scene.board.offset])
	var angle: float = scene.board.angle_degrees
	var offset: float = scene.board.offset
	var index: int = int(scene.state["daily_index"])
	expect(DailyBoard.was_open(day), "the open daily set is saved")
	expect(_journey(day) == journey_before, "daily moves leave the journey save unchanged")
	await _free(scene)

	# Restart: the daily set opens again with the same line.
	scene = _new_scene()
	await _settle()
	expect(scene.state["mode"] == "daily", "after a restart the open Daily Five comes back")
	expect(int(scene.state["daily_index"]) == index, "the same round index comes back")
	expect(absf(scene.board.angle_degrees - angle) < 0.0001 and absf(scene.board.offset - offset) < 0.0001,
		"the same line comes back after a restart")
	expect(_journey(day) == journey_before, "the journey save is unchanged after a restart")

	# Back to the levels: the daily set closes on disk.
	scene._switch_mode("levels")
	expect(not DailyBoard.was_open(day), "leaving Daily Five is saved as closed")
	await _free(scene)

	scene = _new_scene()
	await _settle()
	expect(scene.state["mode"] == "levels", "a restart after leaving opens Levels")
	scene._switch_mode("daily")
	expect(absf(scene.board.angle_degrees - angle) < 0.0001, "Daily Five brings the line back on reopen")
	scene._switch_mode("levels")
	await _free(scene)

	# A saved line for another day is ignored.
	DailyBoard.save("2000-01-01", true, {"daily_index": 0, "seed": 1, "angle": 40.0, "offset": 0.2})
	scene = _new_scene()
	await _settle()
	expect(scene.state["mode"] == "levels", "another day's open set is not reopened")
	scene._switch_mode("daily")
	expect(scene.board.angle_degrees == 0.0 and scene.board.offset == 0.0,
		"another day's line is not used for today")
	await _free(scene)

	_clean()
	print("daily resume checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
