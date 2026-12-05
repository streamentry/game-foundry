extends SceneTree
## Quiet Shot ghost trail: the last miss stays as a faint dashed trail while re-aiming,
## is never drawn over a shown result, and is cleared by a new or reloaded board.
const Factory = preload("res://scripts/board_factory.gd")
const Rules = preload("res://scripts/ray_rules.gd")
const ShotBoard = preload("res://scripts/shot_board.gd")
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
		push_error("ghost trail test watchdog")
		quit(1))
	call_deferred("_run")


func _find_miss(level: Dictionary) -> float:
	var angle := -85.0
	while angle <= -10.0:
		if not bool(Rules.simulate(level, angle)["won"]):
			return angle
		angle += 1.0
	return -85.0


func _run() -> void:
	var level := Factory.make(2)
	var miss_angle := _find_miss(level)
	var miss: Dictionary = Rules.simulate(level, miss_angle)
	expect(not bool(miss["won"]), "a miss angle was found for board 3")

	var board: Control = ShotBoard.new()
	root.add_child(board)
	board.size = Vector2(390, 390)
	board.set_board(level, miss_angle)

	expect(board.ghost_path.is_empty(), "ghost starts empty")

	board.show_result(miss)
	expect(board.ghost_path.is_empty(), "showing a result does not create a ghost")

	board.reset_result()
	expect(board.ghost_path.size() == (miss["path"] as PackedVector2Array).size(), "reset keeps the miss path as ghost (size)")
	var miss_path: PackedVector2Array = miss["path"]
	var same_points: bool = board.ghost_path.size() == miss_path.size()
	if same_points:
		for i in range(board.ghost_path.size()):
			if board.ghost_path[i] != miss_path[i]:
				same_points = false
				break
	expect(same_points, "reset keeps the miss path as ghost (points)")

	# Re-aiming must keep the ghost.
	board.set_aim(miss_angle + 2.0)
	expect(board.ghost_path.size() == miss_path.size(), "set_aim does not clear the ghost")

	# Drawing with a ghost present must not error.
	await process_frame
	await process_frame

	# A new board has no ghost.
	board.set_board(Factory.make(3), -45.0)
	expect(board.ghost_path.is_empty(), "set_board clears the ghost")

	# Reset with nothing shot leaves the ghost empty.
	board.reset_result()
	expect(board.ghost_path.is_empty(), "reset with no shot keeps the ghost empty")
	board.set_aim(-50.0)
	expect(board.ghost_path.is_empty(), "set_aim does not create a ghost")

	await process_frame
	await process_frame
	board.queue_free()
	await process_frame
	print("ghost trail: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
