extends SceneTree
## The real scene plays through its own methods: refused taps, picking, clearing a pair, undo,
## hints, Add rows and the spare add, save and resume, a damaged save, a whole board played
## through taps to the cleared sheet, and moving to the next board.
const R = preload("res://scripts/rules.gd")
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
		push_error("scene watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://ten_pair_v1.json", "user://ten_pair_v1.json.tmp"]:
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


func _non_pair(cells: Array, from: int) -> int:
	for j in cells.size():
		if j != from and cells[j] != 0 and not R.can_pair(cells, mini(from, j), maxi(from, j)):
			return j
	return -1


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	expect(scene.st["moves"].is_empty() and scene.board_no == 1 and (scene.st["cells"] as Array).size() == 24, "a board is dealt")
	expect(scene.coach_step == 0 and scene.status.text == "Tap a tile to pick it.", "first launch starts the coach")
	var cells: Array = scene.st["cells"]
	var h := R.hint(scene.st)
	var a: int = h["a"]
	var b: int = h["b"]
	# Pick, deselect, pick again.
	scene.tap_tile(a)
	expect(scene.sel == a and scene.coach_step == 1 and scene.board.tile_at(a).lifted, "tapping picks a tile and advances the coach")
	scene.tap_tile(a)
	expect(scene.sel < 0 and not scene.board.tile_at(a).lifted, "tapping it again lets go")
	# A refused pair says why and moves the pick.
	scene.tap_tile(a)
	var bad := _non_pair(cells, a)
	var key_before := str(scene.st["cells"])
	scene.tap_tile(bad)
	expect(str(scene.st["cells"]) == key_before and scene.note != "", "a non-matching tap changes nothing and says why: %s" % scene.note)
	expect(scene.sel == bad, "the pick moves to the tile you tapped")
	scene.tap_tile(bad)
	# Clear a pair.
	scene.tap_tile(a)
	scene.tap_tile(b)
	expect(R.remaining(scene.st) == 22 and scene.sel < 0, "a matching pair clears")
	expect(scene.coach_step == 2, "the first clear advances the coach")
	expect(scene.can_undo() and not scene.undo_btn.disabled, "undo is available")
	scene.undo()
	expect(R.remaining(scene.st) == 24 and (scene.st["cells"] as Array) == cells and not scene.can_undo(), "undo takes the pair back exactly")
	# Hint.
	scene.hint()
	expect(scene.hint_a >= 0 and R.can_pair(scene.st["cells"], scene.hint_a, scene.hint_b) and scene.why_text != "", "the hint names a legal pair and why: %s" % scene.why_text)
	expect(scene.board.tile_at(scene.hint_a).hinted and scene.board.tile_at(scene.hint_b).hinted, "both hinted tiles are marked")
	# Add rows.
	var n0 := R.remaining(scene.st)
	scene.add_rows()
	expect(R.remaining(scene.st) == 2 * n0 and scene.st["adds"] == 1, "Add rows doubles the tiles and uses a pip")
	expect(scene.pips.left == R.ADDS_MAX - 1, "the pips show one add used")
	scene.undo()
	expect(R.remaining(scene.st) == n0 and scene.st["adds"] == 0, "undo takes an add back")
	# Save and resume mid-board with undo available.
	scene.tap_tile(a)
	scene.tap_tile(b)
	scene.add_rows()
	scene.persist()
	var snap_cells: Array = (scene.st["cells"] as Array).duplicate()
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(5)
	expect(again.st["cells"] == snap_cells, "the board resumes where it was left")
	expect(again.can_undo() and again.coach_step >= 2, "undo and the coach survive a restart")
	again.queue_free()
	await _settle(2)
	# A damaged save falls back to a fresh board.
	var f := FileAccess.open("user://ten_pair_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"board_no":4,"moves":[[0,0],[9,9]]}}')
	f.close()
	var third := _fresh()
	await _settle(5)
	expect(third.board_no == 4 and third.st["moves"].is_empty(), "a damaged save falls back to a fresh board")
	third.queue_free()
	await _settle(2)
	_clean()
	await _stuck_and_spare()
	await _whole_board()
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _stuck_and_spare() -> void:
	var scene := _fresh()
	await _settle(4)
	scene.qa_reset(7)
	scene.qa_play_solution(500, true)
	await _settle(2)
	expect(R.stuck(scene.st) and scene.status.text == "No pairs. Add rows.", "stuck with adds left: %s" % scene.status.text)
	expect(not scene.add_btn.disabled, "Add rows is available when stuck")
	# Use up the adds on a hand-made stuck board, then the spare.
	scene.st = R.fresh(7, [1, 2, 3, 4, 5, 6, 7, 8])
	scene.st["adds"] = R.ADDS_MAX
	scene.render()
	await _settle(2)
	expect(scene.add_btn.text == "Free add" and not scene.add_btn.disabled, "the spare add is offered once: %s" % scene.add_btn.text)
	expect(scene.status.text == "No pairs. One free add.", "status explains it: %s" % scene.status.text)
	scene.add_btn.pressed.emit()
	await _settle(2)
	expect(scene.st["spare"] == true and R.remaining(scene.st) == 16 and scene.st["adds"] == R.ADDS_MAX, "the spare add was used without a pip")
	expect(not scene.pips.spare_unused, "the diamond shows it is used")
	scene.st = R.fresh(7, [1, 2, 3, 4, 5, 6, 7, 8])
	scene.st["adds"] = R.ADDS_MAX
	scene.st["spare"] = true
	scene.render()
	await _settle(2)
	expect(scene.add_btn.disabled and scene.status.text == "No pairs left. Undo a step.", "all adds used and stuck: offers undo (%s)" % scene.status.text)
	scene.queue_free()
	await _settle(2)


func _whole_board() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.qa_reset(7)
	var steps: int = scene.qa_play_solution(500)
	await _settle(3)
	expect(steps > 5 and R.won(scene.st), "a whole board plays through taps to a win (%d steps)" % steps)
	expect(scene.boards_cleared == 1 and scene.status.text == "Board cleared.", "winning counts the board")
	expect(scene.sheet_layer.get_child_count() > 0, "the cleared sheet is open")
	expect(scene.hint_btn.disabled and scene.add_btn.disabled, "hint and add are off on a cleared board")
	expect(scene.can_undo(), "undo still works after a win")
	scene.sheets.close_sheets()
	scene.undo()
	expect(not R.won(scene.st), "undo reopens the board")
	var before: int = scene.board_no
	scene.next_board()
	await _settle(3)
	expect(scene.board_no == before + 1 and scene.st["moves"].is_empty(), "the next board starts")
	scene.queue_free()
	await _settle(2)
