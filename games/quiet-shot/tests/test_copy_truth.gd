extends SceneTree
## Copy truth: mirrors are drawn cream and the trail is amber, so no player-facing quoted
## string in the HUD scripts may call anything "blue" (board names in board_factory.gd are
## not scanned). On the real scene at 390x844: the screen-reader board text starts with the
## BoardText summary and says "Not fired yet." before a shot; the shot notebook appears after
## a shot and is kept through Retry; Today's board starts with no notebook and no ghost trail,
## and returning to the journey clears the notebook again.
const Rules = preload("res://scripts/ray_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const BoardText = preload("res://scripts/board_text.gd")
const SCANNED := [
	"res://scripts/main.gd",
	"res://scripts/hints.gd",
	"res://scripts/board_text.gd",
	"res://scripts/shot_log.gd",
]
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
		push_error("copy truth watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	HintLog.clear_all()
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Returns "path:line" for every line whose double-quoted part contains "blue".
## Odd pieces of a split on the quote character are the quoted parts.
func _blue_quotes(path: String) -> Array:
	var found: Array = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		found.append("cannot open " + path)
		return found
	var number: int = 0
	while not file.eof_reached():
		var line: String = file.get_line()
		number += 1
		var pieces: PackedStringArray = line.split("\"")
		for i in range(1, pieces.size(), 2):
			if pieces[i].to_lower().contains("blue"):
				found.append("%s:%d" % [path, number])
	return found


func _run() -> void:
	_clean()
	var copy_bad: Array = []
	for path in SCANNED:
		copy_bad.append_array(_blue_quotes(path))
	expect(copy_bad.is_empty(), "no quoted UI copy says blue: %s" % str(copy_bad))

	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(2):
		await process_frame

	var board = scene.board
	var before_shot: String = board.accessibility_description
	expect(before_shot.begins_with(BoardText.describe(scene.current, float(scene.state["angle"]), scene.result)),
		"the board description starts with the board text summary")
	expect(before_shot.contains("Not fired yet."), "the description says Not fired yet. before a shot")
	expect(scene.shot_log.is_empty() and not scene.shot_log_label.visible, "no notebook before a shot")

	var miss_angle: float = 0.0
	var found_miss: bool = false
	for a in range(-85, -9):
		if not bool(Rules.simulate(scene.current, float(a))["won"]):
			miss_angle = float(a)
			found_miss = true
			break
	expect(found_miss, "the board has an aim that misses")
	scene._set_angle(miss_angle)
	scene.motion.reduced_motion = true  # the shot lands at once
	scene._fire()
	expect(scene.shot_log_label.visible, "the notebook shows after a shot")
	expect(scene.shot_log_label.text.begins_with("Earlier shots:"), "the notebook starts with Earlier shots:")
	expect(board.accessibility_description.contains("Last shot cleared"),
		"the description reports the last shot after firing")

	scene._retry()
	expect(board.ghost_path.size() > 1, "Adjust and retry keeps the last shot as a ghost trail")
	expect(scene.shot_log_label.visible, "the notebook stays through Adjust and retry")

	scene._toggle_daily()
	expect(scene.shot_log.is_empty() and not scene.shot_log_label.visible,
		"Today's board starts with no notebook")
	expect(board.ghost_path.is_empty(), "Today's board starts with no ghost trail")
	scene._toggle_daily()
	expect(scene.shot_log.is_empty() and not scene.shot_log_label.visible,
		"returning to the journey clears the notebook")

	scene.queue_free()
	await process_frame
	_clean()
	print("Quiet Shot copy truth: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
