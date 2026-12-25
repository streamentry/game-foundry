extends SceneTree
## The real scene: first move by touch, the others' replies, undo, hint, save and resume,
## records, backup, look change, review and nudge wiring.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Tape = preload("res://scripts/tape.gd")
const Save = preload("res://scripts/save.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("scene test watchdog")
		quit(1))
	call_deferred("_run")


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:
		await process_frame
	return scene


func _close(scene: Node) -> void:
	scene.queue_free()
	await process_frame


func _run() -> void:
	_wipe()
	root.size = Vector2i(414, 896)
	var s: Node = await _open()
	await _first_moves(s)
	await _targets(s)
	await _undo(s)
	await _hints(s)
	await _others_paths(s)
	await _resume(s)
	s = await _open()
	await _whole_games(s)
	await _backup(s)
	await _sheets_keep_focus(s)
	await _close(s)
	await _bad_saves()
	_nudge_rules()
	_wipe()
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _first_moves(s: Node) -> void:
	_short_game(s)
	s.set_up({"short": false})
	expect(s.st["n"] == 3 and s.st["log"].is_empty() and s.my_turn(), "a full game opens on a fresh star with three sides, you to move")
	expect(s.status.text == "Tap a pearl button on the star.", "the coach starts with the first action")
	var from: int = R.all_moves(s.st)[0][0]
	var to: int = R.all_moves(s.st)[0][1]
	_touch(s, from)
	expect(s.picked == from and s.reach.keys() == R.moves_from(s.st, from).keys(), "a touch picks a button up and lights every hole it reaches")
	expect(s.status.text == "Tap a lit hole to see the path." and s.st["log"].is_empty(), "the coach moves on")
	_touch(s, to)
	expect(s.aim == to and s.st["log"].is_empty() and not s.move_btn.disabled, "a lit hole draws the path and moves nothing yet")
	expect(s.status.text == "Tap it again to move.", "the coach asks for the second tap")
	_touch(s, to)
	expect(s.st["log"][0] == [from, to] and s.st["log"].size() == 3 and s.my_turn(), "the second tap moves, the others answer, and it is your turn")
	expect(s.trail() == [1, 2], "the others' paths stay drawn")
	expect(s.status.text == "Fill the point across from you.", "then the goal")
	# Changing your mind costs nothing.
	var m: Array = R.all_moves(s.st)[0]
	_touch(s, m[0])
	_touch(s, m[1])
	s.tap_hole(-1)
	expect(s.picked == -1 and s.aim == -1 and s.st["log"].size() == 3, "a tap elsewhere puts the button down")
	_touch(s, m[0])
	_touch(s, m[1])
	s.move_btn.pressed.emit()
	expect(s.st["log"].size() == 6, "Move does what the second tap does")
	s.data["twice"] = false
	m = R.all_moves(s.st)[0]
	_touch(s, m[0])
	_touch(s, m[1])
	expect(s.st["log"].size() == 9, "with Tap twice off, one tap on a lit hole moves")
	s.data["twice"] = true


## The first launch opens on a short game: first moves made, a hop to be had, your turn.
func _short_game(s: Node) -> void:
	expect(s.data["short"] and s.st["log"].size() == 24 and s.my_turn(), "opens on a short game with eight rounds made, you to move")
	expect(not s.can_undo() and s.trail().is_empty(), "the moves made for you are not yours to undo, and are not drawn as news")
	expect(R.all_moves(s.st).any(func(m: Array) -> bool: return m[2].size() >= 3), "there is a chain of hops to find at once")
	var before: Dictionary = s.st.duplicate(true)
	s._qa_moves(1)
	expect(s.can_undo(), "your own first move can be undone")
	s.undo()
	expect(s.st == before and not s.can_undo(), "undo stops where you started")
	for n in R.SEATS:
		for number in 3:
			var st := AI.opening(n, 0, number)
			expect(st["log"].size() == 8 * n and st["turn"] == 0 and not R.is_over(st), "%d sides: a short game starts on your turn" % n)
			var far: Array = range(n).map(func(side: int) -> float: return Tape.progress(st, side))
			expect(far.max() - far.min() <= 0.15, "%d sides: nobody starts far ahead (%.2f)" % [n, far.max() - far.min()])
	s.data["coach"] = 0


## A real press and release through the star's own input.
func _touch(s: Node, h: int, off: Vector2 = Vector2.ZERO) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = s.star.at(h) + off
		s.star._gui_input(ev)


## Touches land on the nearest hole that means something; keyboard targets keep 44 pt; the
## whole star fits both phones with every number of sides.
func _targets(s: Node) -> void:
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		for n in R.SEATS:
			s.set_up({"n": n})
			for i in 8:  # a resize settles over a few frames
				await process_frame
			expect(s.star.gap >= 27.0, "%s, %d sides: holes are at least 27 pt apart (%.1f)" % [size, n, s.star.gap])
			var room := Rect2(Vector2.ZERO, s.star.size)
			for h in R.count():
				expect(room.has_point(s.star.at(h)), "every hole is on the screen")
			for b in s.star.holes:
				expect(b.size.x >= 44.0 and b.size.y >= 44.0 and room.grow(0.5).encloses(Rect2(b.position, b.size)), "keyboard targets are 44 pt and inside: %s in %s" % [Rect2(b.position, b.size), room])
			for t in s.star.tags:
				var r := Rect2(t.position, t.size)
				expect(room.grow(1.0).encloses(r), "%s, %d sides: the name %s stays on screen" % [size, n, t.name_label.text])
				for h in R.count():
					expect(not r.has_point(s.star.at(h)), "a name never covers a hole")
			expect(s.page.get_combined_minimum_size().y <= s.scroll.size.y + 0.5, "%s, %d sides: no scrolling to play" % [size, n])
			var rng := RandomNumberGenerator.new()
			rng.seed = n
			for h in R.holes_of(s.st, 0):
				var off: Vector2 = Vector2.from_angle(rng.randf() * TAU) * s.star.gap * 0.45
				expect(s.star.nearest(s.star.at(h) + off) == h, "a touch up to 12 pt off still finds its button")
			expect(s.star.nearest(s.star.at(R.row_holes(0)[4])) == -1, "a touch far from anything useful does nothing")
	root.size = Vector2i(414, 896)
	s.set_up({"n": 3, "level": "gentle"})


func _undo(s: Node) -> void:
	s._qa_moves(1)
	s.data["first"] = 1
	s.new_game()
	expect(s.st["first"] == 2 and s.st["log"].size() == 1 and s.my_turn(), "the start moves on by one side each game")
	expect(not s.can_undo(), "nothing to undo before your first move")
	s._qa_moves(4)
	var before: Array = s.st["log"].duplicate(true)
	s._qa_moves(1)
	var after: Array = s.st["log"].duplicate(true)
	s.undo()
	expect(s.st["log"] == before, "undo returns to just before your last move")
	s.tap_hole(after[before.size()][0])
	s.tap_hole(after[before.size()][1])
	s.commit()
	expect(s.st["log"] == after, "the same move gets the same answers")
	while s.can_undo():
		s.undo()
	expect(not 0 in s.st["by"] and s.my_turn(), "undo reaches your first move")


func _hints(s: Node) -> void:
	s.new_game()
	var before: Dictionary = s.st.duplicate(true)
	s.hint()
	expect(s.aim >= 0 and s.st == before and s.why_text != "", "a hint draws a path, explains it and moves nothing")
	expect(R.moves_from(s.st, s.picked).has(s.aim), "the hinted move is legal")
	var want := [s.picked, s.aim]
	s.hint()
	expect(s.st["log"][before["log"].size()] == want, "Hint again makes that move")


func _others_paths(s: Node) -> void:
	s.qa_mode("trail")
	var t: Array = s.trail()
	expect(t.size() == 1 and s.st["paths"][t[0]].size() >= 5, "a long reply is drawn landing by landing")
	expect(s.status.accessibility_description.contains("Tilly moved: Row"), "and spoken")
	s.qa_mode("six")
	expect(s.trail().size() == 5, "five replies leave five paths")
	var before: Array = s.trail()
	s.tap_hole(R.all_moves(s.st)[0][0])
	expect(s.trail() == before, "they stay while you think")
	s._drop()


func _resume(s: Node) -> void:
	s.qa_mode("mid")
	var st: Dictionary = s.st.duplicate(true)
	await _close(s)
	var again: Node = await _open()
	expect(again.st == st, "a restart resumes the same star")
	# Killed while the others were moving: they carry on instead of losing their turns.
	var data: Dictionary = again.data.duplicate(true)
	await _close(again)
	var m: Array = R.all_moves(R.new_game(3, 0))[0]
	data["log"] = [[m[0], m[1]]]
	data["first"] = 0
	Save.write(data)
	again = await _open()
	expect(again.my_turn() and again.st["log"].size() == 3, "a save from another side's turn continues")
	await _close(again)


func _whole_games(s: Node) -> void:
	var finished: int = s.data["finished"]
	for mode in ["win", "lose"]:
		s.data["records"] = {}
		s.qa_mode(mode)
		await process_frame
		var level := "gentle" if mode == "win" else "sharp"
		var r: Dictionary = s.data["records"][level]
		expect(R.is_over(s.st) and r["played"] >= 1 and r["won"] <= r["played"], "%s is recorded %s" % [mode, r])
		expect(r["won"] >= 1 if mode == "win" else r["played"] > r["won"], "%s counts the right way" % mode)
		expect(s.sheet_layer.find_child("ResultSheet", true, false) != null, "%s shows the result" % mode)
		var played: int = r["played"]
		s._resume()
		expect(s.data["records"][level]["played"] == played, "a finished game is counted once")
		expect(not s.can_undo(), "a finished game cannot be undone")
	expect(s.data["finished"] > finished, "finished games are counted for the review request")
	expect(not s.review.maybe_request_review(1, true), "no review request without the native plugin and three days")
	s.sheets.close_and_return()


func _backup(s: Node) -> void:
	s.qa_mode("mid")
	s.persist()
	var text := Save.backup(s.data)
	var log_was: Array = s.st["log"].duplicate(true)
	expect(text.contains("\n") and text.contains("\"game\": \"Hopstitch\""), "the backup is readable text")
	s.new_game()
	expect(not s.adopt_backup("hello") and not s.adopt_backup("{\"game\":\"Other\",\"version\":1,\"state\":{}}"), "other text is refused")
	expect(s.st["log"] != log_was, "a refused backup changes nothing")
	expect(s.adopt_backup(text) and s.st["log"] == log_was, "a backup brings the game back")
	for look in ["dusk", "day"]:
		s.sheets._set_look(look)
		await process_frame
		expect(s.st["log"] == log_was and s.data["look"] == look, "changing the look keeps the game")
	s.sheets.close_and_return()


func _sheets_keep_focus(s: Node) -> void:
	for opener in ["open_menu", "open_help", "open_languages"]:
		s.sheets.call(opener)
		for i in 3:
			await process_frame
		var f: Control = root.gui_get_focus_owner()
		expect(f != null and s.sheet_layer.is_ancestor_of(f), "%s focuses a control in the sheet" % opener)
		for i in 60:
			var nx := f.find_next_valid_focus()
			if nx == null:
				break
			f = nx
			expect(s.sheet_layer.is_ancestor_of(f), "%s: Tab stays in the sheet" % opener)
		s.sheets.close_and_return()
		await process_frame
		expect(root.gui_get_focus_owner() in [s.menu_btn, s.help_btn], "%s: closing gives focus back" % opener)
	s.sheets.open_menu()
	expect(s.sheet_layer.find_children("ReduceMotionToggle", "", true, false).size() == 1, "one Reduce motion switch")
	expect(s.sheet_layer.find_child("NudgeToggle", true, false) == null, "no reminder switch while nothing can be sent")
	s.sheets.close_and_return()


func _bad_saves() -> void:
	for text in ["", "not json", "[]", "{\"version\":1}", "{\"version\":9,\"state\":{}}",
			"{\"version\":1,\"state\":{\"n\":5,\"log\":[[1,1]],\"level\":5,\"first\":\"x\",\"coach\":-4,\"records\":{\"sharp\":{\"played\":2,\"won\":9}}}}",
			"{\"version\":1,\"state\":{\"n\":3,\"first\":0,\"log\":[[3,3]],\"twice\":\"no\"}}"]:
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var s: Node = await _open()
		expect(s.st["n"] == 3 and s.my_turn() and s.st["log"].size() == 24 and s.data["lead"] == 24, "a damaged save opens a fresh game: %s" % text.left(30))
		await _close(s)


## 30 simulated days: caps, quiet hours, no line twice in a month, nothing without consent.
func _nudge_rules() -> void:
	for bank in [Nudges.LOOSE_THREAD, Nudges.LAST_BUTTON]:
		var errs: Array = Scheduler.validate_bank(bank)
		expect(errs.is_empty(), "the lines pass the bank rules: %s" % [errs])
	var m: Array = R.all_moves(R.new_game(3, 0))[0]
	var st := R.replay(3, 0, [[m[0], m[1]]])
	var n := Nudges.new()
	expect(not n.offer(st, "Vera", 1)["scheduled"], "nothing without consent")
	n.scheduler.set_consent(true)
	n.scheduler.set_in_session(true)
	expect(n.offer(st, "Vera", 1)["reason"] == "in_session", "nothing while playing")
	n.scheduler.set_in_session(false)
	expect(not n.offer(R.new_game(3, 0), "Vera", 1)["scheduled"], "an untouched star earns nothing")
	var seen := {}
	var days: Array = []
	for day in range(100, 130):
		for again in 2:
			var got: Dictionary = n.offer(st, "Vera", day)
			if got["scheduled"]:
				expect(not seen.has(got["text"]), "no line repeats within the month")
				expect(not n.scheduler.is_quiet_hour(got["hour"]), "quiet hours hold")
				expect(not got["text"].contains("{"), "the line is complete")
				seen[got["text"]] = true
				days.append(day)
	for d in days:
		expect(days.count(d) == 1, "at most one a day")
		expect(days.filter(func(x: int) -> bool: return x <= d and d - x < 7).size() <= 3, "at most three a week")
	n.scheduler.record_ignored()
	n.scheduler.record_ignored()
	expect(n.offer(st, "Vera", 200)["reason"] == "paused_after_ignores", "two ignored nudges pause them")
