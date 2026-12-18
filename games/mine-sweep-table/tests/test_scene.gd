extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## The real scene plays through its own methods: a refused flag, the first dig, undo to the start,
## hints that open a safe square and explain it, flags and the mine counter, chord refusals and a
## chord, a lost board with exactly one undo, a won board, save and resume, a damaged save, the
## daily board, level switches with a rebuilt grid, the timer and persisted settings.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("scene watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://mine_sweep_v1.json", "user://mine_sweep_v1.json.tmp"]:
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


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	expect(R.valid(scene.st) and scene.st["phase"] == "ready", "a board is ready for the first dig")
	expect(scene.coach_step == 0, "first launch starts the coach")
	expect(scene.board.cells.size() == 48 and scene.board.cols == 6 and scene.board.rows == 8, "Beginner builds a 6 x 8 grid")
	expect(scene.hint_btn.disabled and scene.undo_btn.disabled, "hint and undo wait for the first dig")
	# A flag before the first dig is refused with a reason.
	scene.set_flag_mode(true)
	var start_key := R.key(scene.st)
	scene.tap_cell(0)
	expect(R.key(scene.st) == start_key and scene.note != "", "a flag before the first dig changes nothing and says why")
	scene.set_flag_mode(false)
	# First dig, then undo to the start.
	var first: int = scene.qa_first_cell()
	scene.tap_cell(first)
	expect(scene.st["phase"] == "play" and R.opened(scene.st) >= 2, "the first dig opens an area")
	expect(scene.coach_step == 1, "digging advances the coach")
	expect(scene.can_undo() and not scene.hint_btn.disabled, "undo and hint are available after the first dig")
	scene.undo()
	expect(R.key(scene.st) == start_key and not scene.can_undo(), "undo takes the first dig back exactly")
	scene.tap_cell(first)
	var after_first := R.key(scene.st)
	# A hint opens a safe square, lights it and explains itself.
	var opened_before := R.opened(scene.st)
	scene.hint()
	expect(R.opened(scene.st) > opened_before and scene.hint_cell >= 0 and scene.hints_used == 1, "a hint opens a square")
	expect(not (scene.st["mines"] as Array).has(scene.hint_cell), "the hinted square is not a mine")
	expect(scene.why_text.length() > 15 and scene.status.text == "The lit square is safe.", "the hint explains itself: %s" % scene.why_text)
	expect(scene.board.cell(scene.hint_cell).lit, "the hinted square is lit")
	scene.undo()
	expect(R.key(scene.st) == after_first, "undo takes a hint back")
	# Flags and the counter.
	scene.set_flag_mode(true)
	var hidden := -1
	for i in R.size(scene.st):
		if int(scene.st["cells"][i]) == R.HIDDEN:
			hidden = i
			break
	scene.tap_cell(hidden)
	expect(R.flags(scene.st) == 1 and scene.counter.text == str(int(scene.st["n"]) - 1), "a flag lowers the mine counter")
	expect(scene.board.cell(hidden).kind == "flag", "the flagged square draws a flag")
	scene.set_flag_mode(false)
	scene.tap_cell(hidden)
	expect(R.flags(scene.st) == 1 and scene.note != "", "digging a flagged square is refused")
	scene.set_flag_mode(true)
	scene.tap_cell(hidden)
	expect(R.flags(scene.st) == 0, "tapping a flag in Flag mode lifts it")
	scene.set_flag_mode(false)
	# Chord: refused without flags, works with them.
	var chord_cell := -1
	var cnt := R.counts(scene.st)
	for i in R.size(scene.st):
		if int(scene.st["cells"][i]) == R.OPEN and int(cnt[i]) > 0 and not R.open_targets(scene.st, i).is_empty():
			chord_cell = i
			break
	expect(chord_cell >= 0, "the board has a number to chord")
	if chord_cell >= 0:
		var key_before := R.key(scene.st)
		scene.tap_cell(chord_cell)
		expect(R.key(scene.st) == key_before and scene.note.contains("flag"), "a number without its flags refuses: %s" % scene.note)
		var t: Dictionary = scene.st
		for j in R.nbrs(t, chord_cell):
			if (t["mines"] as Array).has(j):
				t = R.toggle_flag(t, j)
		scene.st = t
		scene.render()
		var open_before := R.opened(scene.st)
		scene.tap_cell(chord_cell)
		expect(R.opened(scene.st) > open_before and scene.st["phase"] != "lost", "a fully flagged number opens the squares around it")
	# Lose, one undo, lose again.
	scene.qa_reset(7)
	scene.qa_play_moves(3)
	var mine: int = scene.st["mines"][0]
	for m in scene.st["mines"]:
		if int(scene.st["cells"][m]) == R.HIDDEN:
			mine = m
			break
	scene.tap_cell(mine)
	expect(scene.st["phase"] == "lost" and scene.board.cell(mine).kind == "boom", "digging a mine loses and draws the mine")
	expect(scene.status.text == "You dug a mine." and scene.can_undo(), "a lost board can be undone once")
	scene.undo()
	expect(scene.st["phase"] == "play" and scene.st["lost_undo"] == true, "the undo returns to play")
	scene.tap_cell(mine)
	expect(scene.st["phase"] == "lost" and not scene.can_undo(), "a second loss cannot be undone")
	scene.retry()
	expect(scene.st["phase"] == "play" and R.opened(scene.st) >= 2 and not scene.st["lost_undo"], "retry replays the same layout")
	# Win.
	scene.qa_mode("win")
	await _settle(2)
	expect(scene.st["phase"] == "won" and scene.cleared_total() >= 1, "playing hints to the end wins and counts the board")
	expect(not scene.can_undo() and scene.stamp != null, "a won board cannot be undone and shows the stamp")
	expect(scene.status.text == "Field swept.", "the status says the field is swept")
	# Save and resume mid-board.
	scene.queue_free()
	await _settle(2)
	_clean()
	var again := _fresh()
	await _settle(4)
	again.qa_reset(11)
	again.qa_play_moves(3)
	again.set_flag_mode(true)
	var key_now := R.key(again.st)
	var undo_len: int = again.undo_stack.size()
	again.persist()
	again.queue_free()
	await _settle(2)
	var resumed := _fresh()
	await _settle(4)
	expect(R.key(resumed.st) == key_now, "the board resumes where it was left")
	expect(resumed.undo_stack.size() == undo_len and resumed.flag_mode, "undo history and mode resume")
	expect(resumed.coach_step == 3, "the finished coach stays finished")
	# A damaged save falls back to a fresh board.
	resumed.queue_free()
	await _settle(2)
	var f := FileAccess.open("user://mine_sweep_v1.json", FileAccess.WRITE)
	f.store_string("{\"version\":1,\"state\":{\"level\":2,\"board_no\":[\"x\",null,1e99],\"coach\":\"?\",\"game\":{\"state\":{\"level\":0,\"w\":6,\"h\":8,\"n\":6,\"seed\":1,\"phase\":\"play\",\"cells\":[1,1],\"mines\":[],\"boom\":-1,\"first\":3}}}}")
	f.close()
	var third := _fresh()
	await _settle(4)
	expect(R.valid(third.st) and third.st["phase"] == "ready" and third.level == 2, "a damaged save starts a fresh board on the saved level")
	expect(third.board.cols == 8 and third.board.rows == 10, "Advanced builds an 8 x 10 grid")
	var junk := FileAccess.open("user://mine_sweep_v1.json", FileAccess.WRITE)
	junk.store_string("[1, 2, 3]")
	junk.close()
	third.queue_free()
	await _settle(2)
	var fourth := _fresh()
	await _settle(4)
	expect(R.valid(fourth.st) and fourth.level == 0, "an unreadable save starts fresh")
	# Levels, daily board, timer and settings.
	fourth.start_board(1, false, false)
	expect(fourth.board.cols == 7 and fourth.board.rows == 9 and fourth.board.cells.size() == 63, "Intermediate rebuilds a 7 x 9 grid")
	var seed_a: int = fourth.st["seed"]
	fourth.start_board(1, false, true)
	expect(int(fourth.st["seed"]) != seed_a and fourth.board_label().ends_with("Board 2"), "New board advances the board number")
	var d := Time.get_date_dict_from_system()
	fourth.start_board(1, true, false)
	expect(fourth.daily and int(fourth.st["seed"]) == R.daily_seed(int(d["year"]), int(d["month"]), int(d["day"]), 1), "the daily board uses the daily seed")
	expect(fourth.board_label().contains("Daily"), "the daily board is labelled")
	fourth.timer_on = true
	fourth.elapsed = 75.0
	fourth.render()
	expect(fourth.timer_box.visible and fourth.timer_label.text == "1:15", "the optional timer shows minutes and seconds")
	fourth.timer_on = false
	fourth.render()
	expect(not fourth.timer_box.visible, "the timer is hidden by default")
	fourth.reduced_motion = true
	fourth.persist()
	fourth.queue_free()
	await _settle(2)
	var fifth := _fresh()
	await _settle(4)
	expect(fifth.reduced_motion and fifth.motion.reduced_motion, "Reduce motion is saved")
	fifth.queue_free()
	await _settle(1)
	_clean()
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
