extends SceneTree
## The real scene plays through its own methods: the coach, a refused tap, placing a number,
## undo and redo, pencil notes (and their automatic clean-up), check-as-you-go, erase, hints
## (point, then fill), a whole board solved only by following hints, the solved sheet, saving
## and resuming mid-board, a damaged save, the journey picker and starting a board again.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://killer_sudoku_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("scene watchdog")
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


func _first_empty(scene: Node) -> int:
	for i in 81:
		if int(scene.vals[i]) == 0:
			return i
	return -1


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	expect(scene.board_no == 1 and R.valid_puzzle(scene.p), "board 1 of the journey is loaded and valid")
	expect(scene.coach_step == 0 and scene.hint.get("kind") == "coach", "first launch starts the coach and lights a square")
	expect(scene.filled() == 0 and scene.sel < 0, "the board starts empty with nothing selected")
	# A number before a square is refused, and says why.
	scene.enter_digit(5)
	expect(scene.filled() == 0 and scene.note != "", "a number with no square selected changes nothing and says why")
	# Select the lit square: the coach advances.
	var lit: int = scene.hint["cell"]
	scene.select(lit)
	expect(scene.sel == lit and scene.coach_step == 1, "tapping the lit square selects it and advances the coach")
	var want: int = scene.p["solution"][lit]
	scene.enter_digit(want)
	expect(int(scene.vals[lit]) == want and scene.coach_step == 2, "placing a number advances the coach")
	expect(scene.can_undo() and not scene.can_redo(), "undo is available after a move")
	scene.undo()
	expect(int(scene.vals[lit]) == 0 and scene.can_redo(), "undo takes the number back and redo appears")
	scene.redo()
	expect(int(scene.vals[lit]) == want and not scene.can_redo(), "redo puts it back")
	# Tapping the same number again erases.
	scene.enter_digit(want)
	expect(int(scene.vals[lit]) == 0, "the same number again clears the square")
	scene.undo()
	# Notes: a note goes on an empty square, and placing a number clears it from the neighbours.
	var empty := _first_empty(scene)
	scene.select(empty)
	scene.set_notes_mode(true)
	scene.enter_digit(4)
	scene.enter_digit(6)
	expect(int(scene.notes[empty]) == ((1 << 3) | (1 << 5)), "notes toggle on")
	scene.enter_digit(4)
	expect(int(scene.notes[empty]) == (1 << 5), "a note toggles off")
	scene.set_notes_mode(false)
	var peer: int = R.peers()[empty][0]
	scene.notes[peer] = 1 << 6
	scene.select(empty)
	var d_peer: int = 7
	if int(scene.p["solution"][empty]) != d_peer:
		scene.enter_digit(d_peer)
		expect((int(scene.notes[peer]) & (1 << 6)) == 0, "placing a 7 clears 7 from a neighbour's notes")
		scene.undo()
		expect((int(scene.notes[peer]) & (1 << 6)) != 0, "undo brings the neighbour's note back")
	# Check as I go flags a wrong number at once; off, it does not.
	scene.select(empty)
	var wrong_digit: int = 1 + int(scene.p["solution"][empty]) % 9
	scene.enter_digit(wrong_digit)
	expect(scene.wrong_cells().is_empty(), "with Check as I go off nothing is flagged")
	scene.check_go = true
	expect(empty in scene.wrong_cells(), "with Check as I go on the wrong number is flagged")
	# The hint points at the wrong number first.
	scene.give_hint()
	expect(scene.hint.get("kind") == "wrong" and scene.hint["cell"] == empty and scene.why_text != "", "a hint names the wrong number first")
	scene.erase()
	expect(int(scene.vals[empty]) == 0 and scene.wrong_cells().is_empty(), "erase clears it")
	scene.check_go = false
	# Hint: first tap points, second tap fills, and the fill is right.
	scene.give_hint()
	var cell: int = scene.hint["cell"]
	var digit: int = scene.hint["digit"]
	expect(digit == int(scene.p["solution"][cell]) and scene.hint["text"].split(" ").size() <= 26, "the hint names a correct number with one plain sentence: %s" % scene.hint["text"])
	expect(int(scene.vals[cell]) == 0, "the first tap only points")
	scene.give_hint()
	expect(int(scene.vals[cell]) == digit, "the second tap fills the number in")
	# Follow hints all the way: they never lead astray and the board comes out solved.
	var guard := 0
	while not scene.is_done() and guard < 400:
		guard += 1
		scene.give_hint()
		if scene.hint.get("kind", "") == "wrong":
			scene.erase()
			continue
		scene.give_hint()
	expect(scene.is_done() and scene.solved.has(1), "following the hints solves board 1 (%d taps)" % guard)
	expect(R.is_solved(scene.p, scene.vals), "the solved board matches the solution")
	await _settle(3)
	expect(scene.solved_bar.visible and not scene.pad.visible, "the solved board offers Next board instead of the number pad")
	expect(scene.sheet_layer.get_child_count() > 0, "the solved sheet is open")
	expect(scene.status.text == "Board solved.", "the status line says so")
	# Next board starts board 2 empty.
	scene.next_btn.pressed.emit()
	await _settle(3)
	expect(scene.board_no == 2 and scene.filled() == 0 and scene.pad.visible, "Next board opens board 2")
	# Save and resume mid-board, undo included.
	scene.select(10)
	scene.enter_digit(int(scene.p["solution"][10]))
	scene.persist()
	var key_now := str(scene.vals)
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(5)
	expect(again.board_no == 2 and str(again.vals) == key_now, "the board resumes where it was left")
	expect(again.can_undo(), "undo survives a restart")
	expect(again.solved.has(1) and not again.solved.has(2), "solved boards are remembered")
	# The journey picker moves to another board and remembers this one.
	again.goto_board(14)
	await _settle(2)
	expect(again.board_no == 14 and R.valid_puzzle(again.p) and again.p["diff"] == 1, "board 14 is a Medium board")
	again.goto_board(2)
	await _settle(2)
	expect(str(again.vals) == key_now, "going back to a board restores its progress")
	again.restart_board()
	await _settle(2)
	expect(again.filled() == 0 and again.board_no == 2, "start again clears the board")
	# The menu and journey sheets open without trouble.
	again.sheets.open_menu()
	await _settle(2)
	expect(again.sheet_layer.get_child_count() > 0, "the menu opens")
	again.sheets.open_boards()
	await _settle(2)
	expect(again.sheet_layer.get_child_count() > 0, "the journey sheet opens")
	again.sheets.close_sheets()
	# Boards past the journey are generated on demand.
	again.goto_board(40)
	await _settle(2)
	expect(again.board_no == 40 and R.valid_puzzle(again.p), "a board past the journey is dealt")
	again.queue_free()
	await _settle(2)
	# A damaged save falls back to board 1.
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"board_no":"x","progress":{"1":{"v":[1,2],"n":[3]}},"game":{"undo":[[[1,2]]]}}}')
	f.close()
	var third := _fresh()
	await _settle(5)
	expect(third.board_no == 1 and R.valid_puzzle(third.p) and third.filled() == 0, "a damaged save falls back to a fresh board 1")
	# qa modes build real states.
	for mode in ["mid", "help", "menu", "journey", "wrong", "notes", "hint", "win", "launch"]:
		third.qa_mode(mode)
		await _settle(2)
		expect(R.valid_puzzle(third.p), "qa mode %s leaves a valid board" % mode)
	third.qa_mode("win")
	await _settle(3)
	expect(third.is_done() and third.solved.has(9), "the win mode solves board 9")
	third.queue_free()
	await _settle(2)
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
