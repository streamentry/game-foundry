extends SceneTree
## Quiet Shot lit board: a solved shot marks the mirrors its trail bounced off and
## haloes the cleared targets. A missed shot shows no lit state. Pure helper checks
## run across every authored board.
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
		push_error("lit board test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	var boards_with_reflections := 0
	for index in range(200):
		var level := Factory.make(index)
		var result: Dictionary = Rules.simulate(level, Factory.authored_angle(index))
		expect(bool(result["won"]), "board %d: authored angle wins" % (index + 1))
		var touched: Array[int] = ShotBoard.touched_mirrors(level, result["path"])
		var mirror_count: int = level["mirrors"].size()
		expect(touched.size() <= mirror_count, "board %d: no more touched mirrors than mirrors" % (index + 1))
		var sorted_unique := true
		for i in range(touched.size()):
			expect(touched[i] >= 0 and touched[i] < mirror_count,
				"board %d: touched index %d is valid" % [index + 1, touched[i]])
			if i > 0 and touched[i] <= touched[i - 1]:
				sorted_unique = false
		expect(sorted_unique, "board %d: touched indices sorted and unique" % (index + 1))
		if int(result["reflections"]) > 0:
			boards_with_reflections += 1
			expect(not touched.is_empty(), "board %d: a bounced shot touches a mirror" % (index + 1))
	expect(boards_with_reflections > 0, "some authored boards bounce off mirrors")

	# Board 0 has no mirrors.
	var first := Factory.make(0)
	expect(first["mirrors"].is_empty(), "board 1 has no mirrors")
	var first_result: Dictionary = Rules.simulate(first, Factory.authored_angle(0))
	expect(ShotBoard.touched_mirrors(first, first_result["path"]).is_empty(), "no mirrors means no touched mirrors")

	# Instance checks on a board that bounces.
	var bounce_index := -1
	for index in range(200):
		if int(Rules.simulate(Factory.make(index), Factory.authored_angle(index))["reflections"]) > 0:
			bounce_index = index
			break
	expect(bounce_index >= 0, "found a bouncing board for instance checks")
	if bounce_index < 0:
		_finish()
		return
	var level := Factory.make(bounce_index)
	var win: Dictionary = Rules.simulate(level, Factory.authored_angle(bounce_index))
	var miss_angle := -85.0
	while miss_angle <= -10.0 and bool(Rules.simulate(level, miss_angle)["won"]):
		miss_angle += 1.0
	var miss: Dictionary = Rules.simulate(level, miss_angle)

	var board: Control = ShotBoard.new()
	root.add_child(board)
	board.size = Vector2(390, 390)
	board.set_board(level, Factory.authored_angle(bounce_index))
	expect(not board.is_lit(), "a fresh board is not lit")
	expect(board.lit_mirrors().is_empty(), "a fresh board has no lit mirrors")

	board.show_result(win)
	expect(board.is_lit(), "a solved shot lights the board")
	expect(board.lit_mirrors() == ShotBoard.touched_mirrors(level, win["path"]),
		"lit mirrors equal the touched mirrors of the solved path")
	expect(not board.lit_mirrors().is_empty(), "a bounced solve lights at least one mirror")
	await process_frame
	await process_frame

	board.show_result(miss)
	expect(not board.is_lit(), "a missed shot does not light the board")
	expect(board.lit_mirrors().is_empty(), "a missed shot lights no mirrors")
	await process_frame
	await process_frame

	board.show_result(win)
	board.reset_result()
	expect(not board.is_lit(), "reset turns the lit state off")
	board.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("lit board: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
