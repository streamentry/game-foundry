extends SceneTree
## Scene behaviour of "Taken here" marks: after the neighbour's capture, each square where
## your piece was taken carries a mark until your next tap. Undo and a new game clear it;
## your own capture sets none.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const MAIN := "res://scenes/main.tscn"

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("taken marks scene test watchdog")
		quit(1))
	call_deferred("_run")


func _spawn() -> Node:
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	return scene


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _free(scene: Node) -> void:
	scene.queue_free()
	await _settle(2)


func _marked(scene: Node, i: int) -> bool:
	return scene.board_view.button(i).accessibility_name.contains("taken here")


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var scene := _spawn()
	await _settle(4)
	scene.qa_reset(1)
	scene.qa_hold = true

	# The neighbour (Light) to move with one capture: the man on 17 jumps the dark man on 22 to 26.
	scene._stage({17: -1, 22: 1, 31: 1}, R.LIGHT)
	scene._ai_reply()
	expect(scene.taken_marks.size() == 1 and int(scene.taken_marks[0]) == 22,
		"the neighbour's capture records the taken square 22")
	expect(_marked(scene, 22), "the taken square's accessibility name says taken here")
	expect(scene.board_view.marks.taken_pts.size() == 1, "exactly one taken mark is drawn")
	expect(scene.to_move == R.DARK and not scene.ai_wait, "after the neighbour's capture it is your move")

	# Your next tap clears the marks and the accessibility text.
	scene.tap_square(31)
	expect(scene.taken_marks.is_empty(), "your next tap clears taken_marks")
	expect(not _marked(scene, 22), "your next tap removes the taken here text")
	expect(scene.board_view.marks.taken_pts.size() == 0, "your next tap removes the taken marks")

	# Undo clears the marks: a quiet move by you, then the neighbour's capture, then undo.
	scene._stage({13: 1, 17: -1, 22: 1, 31: 1}, R.DARK)
	scene.tap_square(31)
	scene.tap_square(27)
	expect(scene.to_move == R.LIGHT and scene.taken_marks.is_empty(), "your quiet move leaves no taken marks")
	scene._ai_reply()
	expect(_marked(scene, 22), "the neighbour's capture after your quiet move marks 22")
	scene.undo()
	expect(scene.taken_marks.is_empty() and not _marked(scene, 22), "undo clears the taken marks")

	# A new game clears the marks.
	scene._stage({17: -1, 22: 1, 31: 1}, R.LIGHT)
	scene._ai_reply()
	expect(_marked(scene, 22), "the capture before the new game marks 22")
	scene.new_game()
	expect(scene.taken_marks.is_empty() and not _marked(scene, 22), "a new game clears the taken marks")

	# Your own capture sets no mark: the dark man on 22 jumps the light man on 17 to 13.
	scene._stage({0: -1, 17: -1, 22: 1}, R.DARK)
	scene.tap_square(22)
	scene.tap_square(13)
	expect(scene.taken_by_you == 1 and scene.taken_marks.is_empty(), "your own capture sets no taken marks")
	expect(scene.board_view.marks.taken_pts.size() == 0, "your own capture draws no taken marks")

	await _free(scene)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("taken marks scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
