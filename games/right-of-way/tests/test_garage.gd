extends SceneTree
## Garage and first-arrival note: the How to play garage list, the new-vehicle status
## note and gold ring (once per tier; undo and redo do not repeat it; reduced motion
## keeps the ring as a static cue), and the reset notices for an unreadable save at launch.
const Main = preload("res://scripts/main.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Settings = preload("res://scripts/settings.gd")

const CUE_WAIT_SECONDS: float = 1.3
const MERGE_NOTE: String = "New on your street: Shuttle, tier 4."

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(60.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Garage test watchdog: the run did not finish")
	quit(1)


func cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Settings.FILE_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func write_raw(text: String) -> void:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _tokens(spec: Dictionary) -> Array:
	var out: Array = []
	for _i in 16:
		out.append(".")
	for k in spec.keys():
		out[int(k)] = spec[k]
	return out


func _garage_checks() -> void:
	var zero: PackedStringArray = Main.garage_text(0).split("\n")
	expect(zero.size() == 8, "the garage lists all eight tiers")
	var all_locked: bool = true
	for line in zero:
		if not line.ends_with("not reached yet"):
			all_locked = false
	expect(all_locked, "a new player has every tier locked")
	expect(zero[0] == "Tier 1: not reached yet", "the first locked line names its tier: %s" % zero[0])

	var five: PackedStringArray = Main.garage_text(5).split("\n")
	var reached_ok: bool = true
	for t in range(1, 6):
		if five[t - 1] != "Tier %d: %s" % [t, Rules.NAMES[t - 1]]:
			reached_ok = false
	expect(reached_ok, "tiers 1 to 5 are named once reached")
	var locked_ok: bool = true
	for t in range(6, 9):
		if five[t - 1] != "Tier %d: not reached yet" % t:
			locked_ok = false
	expect(locked_ok, "tiers 6 to 8 stay locked at 5")

	var top: PackedStringArray = Main.garage_text(8).split("\n")
	expect(top[7] == "Tier 8: Transit Hub", "the top tier is named when reached: %s" % top[7])
	expect(not Main.garage_text(8).contains("not reached"), "every tier is named at 8")


func _scene_checks() -> void:
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.qa_reset(20261205)
	await process_frame
	var cells: Array = app.cells

	# Tier 2 merge with a saved top of 1: the merge makes tier 2, which is not noted.
	app.game = Rules.state_from(Rules.parse_board(_tokens({0: "H1", 1: "H1"})), 5, 77)
	app.history.clear()
	app.data["top_tier"] = 1
	app._move("left")
	expect(app.status_label.text.begins_with("Swiped left"), "a tier 2 arrival is not noted: %s" % app.status_label.text)
	expect(not cells[0].is_milestone_on(), "a tier 2 arrival gets no ring")

	# Two tier 3 Robotaxis merge into tier 4 (Shuttle), the first arrival above the saved top of 3.
	app.game = Rules.state_from(Rules.parse_board(_tokens({0: "H3", 1: "H3"})), 5, 77)
	app.history.clear()
	app.data["top_tier"] = 3
	app._move("left")
	expect(app.status_label.text == MERGE_NOTE, "the first tier 4 arrival is noted: %s" % app.status_label.text)
	expect(cells[0].is_milestone_on(), "the merged tier 4 tile gets the gold ring")
	expect(not cells[1].is_milestone_on(), "a cell without the new tier gets no ring")
	expect(str(cells[0].accessibility_name).ends_with(", new vehicle"), "the spoken name says new vehicle: %s" % cells[0].accessibility_name)
	expect(int(app.data["top_tier"]) == 4, "the garage records tier 4")
	expect(app.garage_label.text.contains("Tier 4: Shuttle"), "the garage lists the new tier")

	# Undo, then the same merge again: the note must not come back.
	app._undo()
	app._move("left")
	expect(not app.status_label.text.begins_with("New on your street"),
		"undo then the same merge does not repeat the note: %s" % app.status_label.text)
	expect(app.status_label.text.begins_with("Swiped left"), "the repeated merge is a normal move: %s" % app.status_label.text)

	# The ring clears after its time.
	await create_timer(CUE_WAIT_SECONDS).timeout
	expect(not cells[0].is_milestone_on(), "the gold ring clears after its time")
	expect(not str(cells[0].accessibility_name).ends_with(", new vehicle"), "the spoken name drops new vehicle after the ring")

	# Reduced motion: the note and the ring still appear, the ring stays static.
	app.reduce_motion = true
	app.game = Rules.state_from(Rules.parse_board(_tokens({0: "H3", 1: "H3"})), 5, 77)
	app.history.clear()
	app.data["top_tier"] = 3
	app._move("left")
	expect(app.status_label.text == MERGE_NOTE, "reduced motion still shows the new-vehicle note")
	expect(cells[0].is_milestone_on(), "reduced motion still shows the gold ring")
	app.reduce_motion = false
	await create_timer(CUE_WAIT_SECONDS).timeout

	app.queue_free()
	await process_frame


func _load_checks() -> void:
	# A save that cannot be parsed at all: the lost-everything notice.
	cleanup()
	write_raw("{ not a save")
	var lost = load("res://scenes/main.tscn").instantiate()
	root.add_child(lost)
	await process_frame
	expect(lost.status_label.text == Main.MSG_SAVE_RESET_LOST, "a corrupt save shows the lost notice: %s" % lost.status_label.text)
	expect(int(lost.data["best"]) == 0, "a corrupt save starts with a zero best")
	lost.queue_free()
	await process_frame
	cleanup()

	# A valid best with a broken game: the kept-best notice, and the best survives.
	write_raw(JSON.stringify({"version": Progress.VERSION, "best": 40, "game": {"cells": "bad"}}))
	var kept = load("res://scenes/main.tscn").instantiate()
	root.add_child(kept)
	await process_frame
	expect(kept.status_label.text == Main.MSG_SAVE_RESET_KEPT, "a broken game shows the kept-best notice: %s" % kept.status_label.text)
	expect(int(kept.data["best"]) == 40, "the best score survives a broken game")
	kept.queue_free()
	await process_frame
	cleanup()

	# No save file: a first launch shows no reset notice.
	var first = load("res://scenes/main.tscn").instantiate()
	root.add_child(first)
	await process_frame
	expect(first.status_label.text != Main.MSG_SAVE_RESET_LOST and first.status_label.text != Main.MSG_SAVE_RESET_KEPT,
		"a first launch shows no reset notice")
	first.queue_free()
	await process_frame
	cleanup()


func _run() -> void:
	cleanup()
	_garage_checks()
	await _scene_checks()
	await _load_checks()
	cleanup()
	print("Garage: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
