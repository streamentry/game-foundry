extends SceneTree
## The real scene plays through its own methods: taps that select and move, refused taps, a
## wrong move with try again and undo, hints, the computer's reply, solving every kind of puzzle,
## the next puzzle, the puzzle list, saving and resuming mid-puzzle, a damaged save, a black-to-move
## board, and solving all 100 puzzles through the taps a player would make.
const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(250.0)
	watchdog.timeout.connect(func() -> void:
		push_error("scene watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://chess_puzzles_v1.json", "user://chess_puzzles_v1.json.tmp"]:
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


func _sq(code: String) -> int:
	return R.parse_sq(code)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	expect(scene.index == 0 and scene.sess.phase == "play" and scene.coach_step == 0, "first launch: puzzle 1, coach on")
	expect(scene.board.buttons.size() == 64 and scene.board.buttons[0].size.x >= 44.0, "64 tappable squares of 44 px or more (%s)" % scene.board.buttons[0].size)
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		await _settle(3)
		var vis: Rect2 = scene.get_viewport().get_visible_rect()
		var scale: float = float(size.x) / vis.size.x if float(size.x) / vis.size.x < float(size.y) / vis.size.y else float(size.y) / vis.size.y
		var bsq: float = scene.board.buttons[0].size.x
		expect(bsq * scale >= 44.0 - 0.6, "%s: squares are %.1f physical px" % [size, bsq * scale])
		var low := 0.0
		for c in scene.find_children("*", "BaseButton", true, false):
			if (c as Control).is_visible_in_tree():
				low = maxf(low, (c as Control).get_global_rect().end.y)
		expect(low <= vis.size.y + 0.5 and scene.board.get_global_rect().end.x <= vis.size.x + 0.5, "%s: every control is on screen" % size)
	root.size = Vector2i(414, 896)
	await _settle(3)
	# Puzzle 1 (m1-01): white Rd6, Bc4, Ke4 against a black king on h8; Rd8 mates.
	var key: int = scene.sess.expected_move()
	var from := R.from_of(key)
	var to := R.to_of(key)
	scene.tap_square(_sq("h8"))
	expect(scene.sel < 0 and scene.note != "", "tapping an enemy piece first says what to tap")
	scene.tap_square(_sq("a1"))
	expect(scene.sel < 0, "tapping an empty square selects nothing")
	scene.tap_square(from)
	expect(scene.sel == from and scene.coach_step == 1, "tapping your piece picks it and advances the coach")
	expect(scene.board.dests.size() > 0 and to in scene.board.dests, "legal squares are marked")
	scene.tap_square(from)
	expect(scene.sel < 0, "tapping it again lets go")
	scene.tap_square(from)
	scene.tap_square(_sq("a1"))
	expect(scene.sel < 0 and scene.note != "", "tapping an illegal square drops the pick and says so")
	# a wrong move: any legal move that is not the answer
	scene.tap_square(from)
	var wrong_to := -1
	for d in scene.sess.destinations(from):
		if d != to:
			wrong_to = d
			break
	if wrong_to < 0:
		for m in scene.sess.legal_moves():
			if m != key:
				scene.sel = -1
				scene.tap_square(R.from_of(m))
				wrong_to = R.to_of(m)
				from = R.from_of(m)
				break
	scene.tap_square(wrong_to)
	expect(scene.sess.phase == "wrong" and scene.status.text == scene.sess.note, "a wrong move shows its sentence: %s" % scene.status.text)
	expect(scene.key_btn.visible and scene.key_btn.accessibility_name == "Try again" and scene.coach_step == scene.COACH.size(), "Try again is offered")
	expect(not scene.hint_btn.disabled and scene.hint_btn.text == "Show me", "after a wrong move the button reads Show me")
	scene.tap_square(_sq("a1"))
	expect(scene.sess.phase == "wrong", "taps do nothing while wrong")
	var before_show: Dictionary = scene.sess.to_dict()
	scene.hint_btn.pressed.emit()
	expect(scene.showing() and scene.status.text != "" and scene.sess.to_dict() == before_show, "Show me plays the reply without changing the puzzle")
	scene.key_btn.pressed.emit()
	expect(scene.sess.phase == "play" and scene.sess.step == 0 and not scene.key_btn.visible, "Try again restores the puzzle")
	# hints: the piece, then the square, and Why? text
	scene.hint()
	expect(scene.board.hint_from == R.from_of(key) and scene.board.hint_to < 0 and scene.why_text.length() > 12, "the first hint lights the piece: %s" % scene.why_text)
	scene.hint()
	expect(scene.board.hint_to == R.to_of(key), "the second hint lights the square")
	expect(scene.status.text.split(" ", false).size() <= 10, "the hint status stays short")
	# undo after a wrong try
	scene.tap_square(R.from_of(key))
	scene.tap_square(R.to_of(key))
	expect(scene.sess.phase == "solved" and scene.is_solved(0) and scene.status.text.begins_with("Checkmate. ") and scene.status.text.contains(P.why(scene.sess.puzzle)), "the mating move solves it and says why: %s" % scene.status.text)
	expect(scene.key_btn.visible and scene.key_btn.accessibility_name == "Next puzzle" and scene.board.mate_sq >= 0, "the mated king is marked and Next is offered")
	expect(scene.strip.done == 1 and scene.solved_count() == 1, "the move diamond is ticked and the count is 1")
	scene.undo()
	expect(scene.sess.phase == "play" and scene.board.mate_sq < 0, "undo reopens a solved puzzle")
	scene.tap_square(R.from_of(key))
	scene.tap_square(R.to_of(key))
	scene.key_btn.pressed.emit()
	expect(scene.index == 1 and scene.sess.phase == "play" and not scene.key_btn.visible, "Next puzzle opens puzzle 2")
	# a mate in two: first move, the computer replies, then the mate
	scene.qa_open("m2-03")
	var p: Dictionary = scene.sess.puzzle
	var k2: int = P.key_move(p)
	scene.tap_square(R.from_of(k2))
	scene.tap_square(R.to_of(k2))
	expect(scene.sess.step == 1 and scene.sess.phase == "play" and scene.sess.last_from == R.from_of(P.reply_move(p)), "the computer has replied (instant)")
	expect(scene.strip.done == 1 and scene.can_undo(), "one diamond ticked, undo available")
	var after_two := R.to_fen(scene.sess.pos)
	scene.persist()
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(5)
	expect(again.sess.puzzle["id"] == "m2-03" and R.to_fen(again.sess.pos) == after_two, "the puzzle resumes mid-way")
	expect(again.can_undo() and again.is_solved(0), "undo and progress survive a restart")
	again.undo()
	expect(again.sess.step == 0, "undo takes back both plies")
	again.qa_solve()
	expect(again.sess.phase == "solved" and again.sess.step == 2, "the second move mates")
	# the list sheet
	again.sheets.open_list()
	await _settle(2)
	var chips: Array = again.sheet_layer.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return str((b as Button).accessibility_name).begins_with("Puzzle "))
	expect(chips.size() == 100, "the list has a chip for each of the 100 puzzles (%d)" % chips.size())
	var current: Array = chips.filter(func(b: Node) -> bool: return (b as Button).accessibility_name.contains("current"))
	expect(current.size() == 1 and (current[0] as Button).accessibility_name.contains("solved"), "the current, solved puzzle is named as such")
	# The group holding the current puzzle (m2-03, group 2) is scrolled into view when the list opens.
	var scrolls: Array = again.sheet_layer.find_children("*", "ScrollContainer", true, false)
	var list_scroll := scrolls[0] as ScrollContainer if not scrolls.is_empty() else null
	await _settle(4)
	expect(list_scroll != null and list_scroll.scroll_vertical > 0, "the list opens at the group of the current puzzle (scroll %d)" % (list_scroll.scroll_vertical if list_scroll else -1))
	(chips[44] as Button).pressed.emit()
	await _settle(2)
	expect(again.index == 44 and again.sheet_layer.get_child_count() == 0, "a chip opens that puzzle and closes the sheet")
	# black to move: the board is turned around
	again.qa_open("fk-03")
	expect(again.sess.player() == R.BLACK and again.board.flipped and not again.strip.white_moves, "a black-to-move puzzle turns the board")
	expect(again.board.square_pos(_sq("a8")).x > again.board.square_pos(_sq("h8")).x or again.board.square_pos(_sq("a1")).y < again.board.square_pos(_sq("a8")).y, "squares are mirrored")
	again.qa_solve()
	expect(again.sess.phase == "solved" and again.board.win_sq >= 0 and again.board.mate_sq < 0, "a fork is solved by winning the piece")
	again.queue_free()
	await _settle(2)
	# a damaged save falls back to puzzle 1
	var f := FileAccess.open("user://chess_puzzles_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"index":3,"solved":["m1-01","nope",7],"session":{"id":"m1-04","moves":[999999]}}}')
	f.close()
	var third := _fresh()
	await _settle(5)
	expect(third.index == 3 and third.sess.phase == "play" and third.sess.step == 0 and third.is_solved(0) and third.solved_count() == 1, "a damaged save keeps what is valid")
	third.queue_free()
	await _settle(2)
	f = FileAccess.open("user://chess_puzzles_v1.json", FileAccess.WRITE)
	f.store_string("{{{ not json")
	f.close()
	var fourth := _fresh()
	await _settle(5)
	expect(fourth.index == 0 and fourth.sess.phase == "play", "an unreadable save starts fresh")
	fourth.queue_free()
	await _settle(2)
	await _all_hundred()
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Solves all 100 puzzles through taps, then checks the next-puzzle order and the whole list.
func _all_hundred() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	for i in P.count():
		expect(scene.index == i, "puzzle %d is open (index %d)" % [i + 1, scene.index])
		scene.qa_solve()
		expect(scene.sess.phase == "solved" and scene.is_solved(i), "puzzle %d solves through taps" % [i + 1])
		if i < P.count() - 1:
			scene.key_btn.pressed.emit()
	expect(scene.solved_count() == 100, "all 100 are solved")
	scene.key_btn.pressed.emit()
	expect(scene.index == 0, "after the last, Next wraps to the first")
	scene.persist()
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(4)
	expect(again.solved_count() == 100, "progress for all 100 persists")
	again.queue_free()
	await _settle(2)
