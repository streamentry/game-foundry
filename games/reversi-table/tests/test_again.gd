extends SceneTree
## Again (Feature 2). board.gd's last_turn() matches an independent recomputation from the history over
## 100 seeded games, at every point of each game. On the real scene: Again leaves the state, the history
## and the saved file untouched; a tap during a timed replay plays the move; the replay runs to its end
## with the numbers 1, 2, 3... ; numbers are shown exactly when the last turn had two or more moves.
const R = preload("res://scripts/rules.gd")
const BoardView = preload("res://scripts/board.gd")
const Save = preload("res://scripts/save.gd")
const P = preload("res://scripts/palette.gd")
const MAIN := "res://scenes/main.tscn"
const GAMES := 100

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("again watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _spawn() -> Node:
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	return scene


## The last turn recomputed from the history without board.gd's flip diff: the legal move's own flips.
func _independent_turn(h: Array) -> Array:
	var n := h.size()
	if n < 2:
		return []
	var last_side := int(h[n - 1]["side"])
	var target := int(h[n - 2]["side"]) if last_side == 0 else -last_side
	var ks: Array = []
	var k := n - 1
	while k >= 1 and int(h[k - 1]["side"]) == target:
		ks.push_front(k)
		k -= 1
	var out: Array = []
	for at in ks:
		var before: Array = h[at - 1]["board"]
		var cell := int(h[at]["last"])
		var mover := int(h[at - 1]["side"])
		var flips: Array = []
		for m in R.legal_moves(before, mover):
			if int(m["cell"]) == cell:
				flips = (m["flips"] as Array).duplicate()
				flips.sort()
		out.append({"cell": cell, "side": mover, "before": before, "flips": flips})
	return out


func _same_turn(got: Array, want: Array) -> bool:
	if got.size() != want.size():
		return false
	for i in got.size():
		var a: Dictionary = got[i]
		var b: Dictionary = want[i]
		var flips: Array = (a["flips"] as Array).duplicate()
		flips.sort()
		if int(a["cell"]) != int(b["cell"]) or int(a["side"]) != int(b["side"]) \
			or a["before"] != b["before"] or flips != b["flips"]:
			return false
	return true


## Numbers on the board, as the discs show them: cell -> number.
func _shown_numbers(scene: Node) -> Dictionary:
	var out := {}
	for i in 64:
		var n: int = scene.board_view.discs[i].number
		if n > 0:
			out[i] = n
	return out


func _file_text() -> String:
	return FileAccess.get_file_as_string(Save.PATH) if FileAccess.file_exists(Save.PATH) else ""


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))

	# 1. last_turn against the independent recomputation, at every point of 100 seeded games.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var mismatches := 0
	var multi := 0
	for g in GAMES:
		var b: Array = R.start()
		var side := R.INK
		var hist: Array = [{"board": b, "side": side, "last": -1}]
		for ply in 150:
			var moves: Array = R.legal_moves(b, side)
			if moves.is_empty():
				break
			var pick: Dictionary = moves[rng.randi_range(0, moves.size() - 1)]
			var cell := int(pick["cell"])
			b = R.apply(b, side, cell)
			side = R.next_side(b, side)
			hist.append({"board": b, "side": side, "last": cell})
			if side == 0:
				break
		for n in range(1, hist.size() + 1):
			var h: Array = hist.slice(0, n)
			var got: Array = BoardView.last_turn(h)
			var want: Array = _independent_turn(h)
			if not _same_turn(got, want):
				mismatches += 1
			if want.size() >= 2:
				multi += 1
	expect(mismatches == 0, "last_turn matches the independent recomputation at every point of %d games (%d mismatches)" % [GAMES, mismatches])
	expect(multi > 0, "the seeded games include turns with two or more moves (%d)" % multi)
	expect(BoardView.last_turn([]).is_empty() and BoardView.last_turn([{"board": R.start(), "side": 1, "last": -1}]).is_empty(), "no turn for a fresh game")

	# 2. Again on the real scene, instant (headless): state, history and the save do not change.
	var scene := _spawn()
	await _settle(4)
	scene.qa_mode("again")
	await _settle(3)
	var turn: Array = BoardView.last_turn(scene.history)
	expect(turn.size() >= 2, "the again position has the computer's two moves in a row (%d)" % turn.size())
	expect(scene.again_btn.visible and not scene.again_btn.disabled, "Again is shown and enabled after the computer's double move")
	var expected_numbers := {}
	for k in turn.size():
		expected_numbers[int(turn[k]["cell"])] = k + 1
	expect(_shown_numbers(scene) == expected_numbers, "the double move shows its numbers at once: %s" % str(_shown_numbers(scene)))

	scene._persist()
	var board_before: Array = scene.board.duplicate(true)
	var history_before: Array = scene.history.duplicate(true)
	var file_before := _file_text()
	scene.again()
	await _settle(3)
	expect(scene.board == board_before, "Again does not change the board")
	expect(scene.history == history_before, "Again does not change the history")
	expect(_file_text() == file_before and file_before != "", "Again does not touch the saved file")
	expect(_shown_numbers(scene) == expected_numbers, "the numbers stay after Again")
	expect(scene.note == P.AGAIN_LINE % P.name_of(scene.opponent), "Again says whose last turn it was (\"%s\")" % scene.note)

	# 3. A single move: no numbers, and Again offers that one move.
	scene.qa_mode("mid")
	await _settle(3)
	var one_turn: Array = BoardView.last_turn(scene.history)
	if one_turn.size() == 1:
		expect(_shown_numbers(scene).is_empty(), "a single move shows no numbers")
		scene.again()
		await _settle(2)
		expect(scene.board == scene.history[scene.history.size() - 1]["board"], "a single-move Again leaves the board as it was")
	else:
		expect(_shown_numbers(scene).is_empty() or one_turn.size() >= 2, "numbers appear only with two or more moves")

	# 4. Timed replay: the numbers come one by one, and a tap during the replay plays the move.
	scene.qa_mode("again")
	await _settle(3)
	scene.qa_timed = true
	scene.again()
	await _settle(2)
	expect(scene._again_on, "a timed replay is running")
	var before_tap: int = scene.history.size()
	var cell := int(R.legal_moves(scene.board, R.INK)[0]["cell"]) if R.legal_moves(scene.board, R.INK).size() > 0 else -1
	scene.tap_cell(cell)
	expect(not scene._again_on, "a tap ends the replay at once")
	expect(scene.history.size() == before_tap + 1 and scene.board[cell] == R.INK and int(scene.history[scene.history.size() - 1]["last"]) == cell,
		"a tap during the replay plays its move")
	await _settle(3)
	scene.qa_timed = false

	# 5. A full timed replay runs to the end: the board returns to the real position, numbers stay.
	scene.qa_mode("again")
	await _settle(3)
	var real_board: Array = scene.board.duplicate(true)
	var real_history: Array = scene.history.duplicate(true)
	scene.qa_timed = true
	scene.again()
	var waited := 0.0
	var seen_partial := false
	while scene._again_on and waited < 12.0:
		await process_frame
		waited += 1.0 / 60.0
		if _shown_numbers(scene).size() > 0 and _shown_numbers(scene).size() < expected_numbers.size():
			seen_partial = true
	await _settle(3)
	expect(not scene._again_on, "the timed replay finishes")
	expect(seen_partial, "the numbers appeared one by one during the replay")
	expect(scene.board == real_board and scene.history == real_history, "the replay ends on the real position and history")
	expect(_shown_numbers(scene) == expected_numbers, "the numbers stay after the replay ends")
	scene.qa_timed = false

	# 6. Again is off when there is no such turn: a fresh game.
	scene.new_game()
	await _settle(3)
	expect(scene.again_btn.disabled, "Again is disabled when there is no turn to replay")
	expect(_shown_numbers(scene).is_empty(), "a fresh game shows no numbers")

	scene.queue_free()
	await _settle(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("again checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
