extends SceneTree
## The last-move mark: one gold ring on the newest disc, whoever dropped it. It follows
## undo, goes with a new game, hides once someone has won, appears when a drop lands
## (not before), and the column that was played last says so to assistive tech.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://four_in_a_row_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("last_move watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


func _done(scene: Node) -> void:
	scene.queue_free()
	await _settle(2)


## The row of the topmost disc in a column (where the newest disc there sits), or -1.
func _top_row(grid: Array, col: int) -> int:
	for r in R.ROWS:
		if grid[r * R.COLS + col] != 0:
			return r
	return -1


func _expect_mark_on_last(scene: Node, message: String) -> void:
	var moves: Array = scene.st["moves"]
	if moves.is_empty():
		expect(not scene.board.last_mark_visible() and scene.board.last_mark_cell() == Vector2i(-1, -1), message + ": hidden with no moves")
		return
	var col: int = moves.back()
	var cell := Vector2i(_top_row(scene.st["grid"], col), col)
	expect(scene.board.last_mark_visible() and scene.board.last_mark_cell() == cell, "%s: mark at %s, expected %s" % [message, scene.board.last_mark_cell(), cell])


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)

	# Fresh game: no mark.
	var scene := _fresh()
	await _settle(5)
	expect(not scene.board.last_mark_visible() and scene.board.last_mark_cell() == Vector2i(-1, -1), "a fresh game has no last-move mark")
	await _done(scene)

	# Two players: each drop moves the mark to the newest disc.
	_clean()
	scene = _fresh()
	await _settle(5)
	scene.qa_reset(1)
	scene.set_opponent("two", 1)
	scene.tap_column(3)
	await _settle(2)
	expect(scene.board.last_mark_cell() == Vector2i(5, 3), "one drop in column 4 marks the bottom disc there")
	expect(scene.board.last_mark_visible(), "the mark is visible after a drop")
	scene.tap_column(3)
	expect(scene.board.last_mark_cell() == Vector2i(4, 3), "player 2's drop moves the mark onto their disc")
	_expect_mark_on_last(scene, "two-player second drop")

	# Undo moves the mark back to the previous last move, then hides with no moves.
	scene.undo()
	expect(scene.board.last_mark_cell() == Vector2i(5, 3), "undo moves the mark to the previous last move")
	scene.undo()
	expect(not scene.board.last_mark_visible() and scene.board.last_mark_cell() == Vector2i(-1, -1), "undo to an empty board hides the mark")

	# New game in two-player mode: hidden on the empty board.
	scene.tap_column(2)
	scene.new_game()
	await _settle(2)
	expect((scene.st["moves"] as Array).is_empty() and not scene.board.last_mark_visible(), "a new game hides the mark")
	await _done(scene)

	# Computer mode: the mark lands on the computer's reply.
	_clean()
	scene = _fresh()
	await _settle(5)
	scene.qa_reset(1)
	scene.tap_column(3)
	await _settle(2)
	expect((scene.st["moves"] as Array).size() == 2, "the computer replied to the drop")
	_expect_mark_on_last(scene, "computer mode after the reply")
	expect(scene.board.last_mark_cell().y == int((scene.st["moves"] as Array).back()), "the mark is on the computer's disc, not ours")
	# A new game where the computer opens: the mark sits on its opening disc.
	scene.new_game()
	await _settle(2)
	expect((scene.st["moves"] as Array).size() == 1, "the computer opens the even-numbered game")
	_expect_mark_on_last(scene, "new game with the computer opening")
	await _done(scene)

	# Drop animation: the mark waits for the disc to land, then appears.
	_clean()
	scene = _fresh()
	await _settle(5)
	scene.qa_reset(1)
	scene.set_opponent("two", 1)
	scene.instant = false
	scene.tap_column(3)
	expect(not scene.board.last_mark_visible(), "the mark is held back while the disc drops")
	await create_timer(0.9).timeout
	expect(scene.board.last_mark_cell() == Vector2i(5, 3), "the mark appears once the drop has landed")
	scene.instant = true
	await _done(scene)

	# A won game hides the mark; undoing the winning move brings it back.
	_clean()
	scene = _fresh()
	await _settle(5)
	scene.qa_reset(3)
	scene.set_opponent("two", 1)
	for c in [0, 1, 0, 1, 0, 1, 0]:
		scene.tap_column(c)
	expect(scene.st["over"] and scene.st["winner"] == 1, "the forced sequence is a win for player 1")
	expect(not scene.board.last_mark_visible() and scene.board.last_mark_cell() == Vector2i(-1, -1), "a won game hides the last-move mark")
	scene.undo()
	expect(not scene.st["over"] and scene.board.last_mark_cell() == Vector2i(3, 1), "undoing the winning move brings the mark back on the previous disc")
	await _done(scene)

	# Accessibility: only the column of the last move says so.
	_clean()
	scene = _fresh()
	await _settle(5)
	scene.qa_reset(1)
	scene.set_opponent("two", 1)
	scene.tap_column(3)
	scene.tap_column(5)
	await _settle(2)
	var named := 0
	for c in scene.board.buttons.size():
		var label: String = (scene.board.buttons[c] as Control).accessibility_name
		var has := label.contains("last played")
		if has:
			named += 1
		expect(has == (c == 5), "column %d accessibility name says last played only for the last move: %s" % [c + 1, label])
	expect(named == 1, "exactly one column says last played")
	scene.undo()
	expect((scene.board.buttons[3] as Control).accessibility_name.contains("last played") and not (scene.board.buttons[5] as Control).accessibility_name.contains("last played"), "after undo the last-played column moves back")
	await _done(scene)

	_clean()
	print("last_move checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
