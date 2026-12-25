extends SceneTree
## One check per defect found by the independent review on 2026-12-25, with its positions.
## Cases that need the others to be mid-turn run with the real timers.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Save = preload("res://scripts/save.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		push_error("regressions watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	_filled_by_a_trade()
	_wall()
	_true_reasons()
	_false_step()
	root.size = Vector2i(375, 667)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await process_frame
	await _asks_first(s)
	_old_reason(s)
	await _back_key(s)
	await _mid_turn(s)
	await _end_under_sheet(s)
	s.queue_free()
	await process_frame
	print("regressions checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## "row.hole" as the game speaks them, rows 1 to 17 from the top.
func _h(text: String) -> int:
	return R.row_holes(int(text.get_slice(".", 0)) - 9)[int(text.get_slice(".", 1)) - 1]


## Another side's trade can put your last button into your point. That fills it, so you win.
func _filled_by_a_trade() -> void:
	var st := R.new_game(3, 0)
	st["board"].fill(-1)
	var sides := ["1.1 2.1 2.2 3.1 3.2 3.3 4.1 4.2 4.3 10.10", "4.4 5.1 5.9 7.9 9.9 11.11 12.11 12.12 13.12 13.13", "5.2 5.3 5.4 5.5 5.6 5.7 5.8 5.10 5.11 5.12"]
	# The second side of three aims at the lower right point, where your tenth button stands in its way.
	for side in 3:
		for t in sides[side].split(" "):
			st["board"][_h(t)] = side
	st["turn"] = 1
	var after := R.play(st, _h("4.4"), _h("10.10"))
	expect(after["log"].size() == 1, "the trade is legal")
	expect(R.home_count(after, 0) == 10 and after["winner"] == 0, "a point filled by someone else's trade still wins (winner %d)" % after["winner"])


## Seven buttons that never leave the front of their start cannot hold a visitor off for ever.
func _wall() -> void:
	for level in AI.LEVELS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var st := R.new_game(2, 0)
		for h in R.point(0):
			st["board"][h] = -1
		for h in R.row_holes(4).filter(func(x: int) -> bool: return R.point_of(x) == 0) + R.row_holes(5) + R.row_holes(6):
			if st["board"].count(0) < 7:
				st["board"][h] = 0
		for t in ["9.1", "9.3", "9.5"]:
			st["board"][_h(t)] = 0
		while not R.is_over(st) and st["log"].size() < 600:
			if st["turn"] == 0:
				var idle: Array = R.all_moves(st).filter(func(m: Array) -> bool: return R.point_of(m[0]) != 0 and R.point_of(m[1]) == -1)
				var m: Array = idle[rng.randi() % idle.size()] if not idle.is_empty() else R.all_moves(st)[0]
				st = R.play(st, m[0], m[1])
			else:
				var c := AI.choose(st, level, rng)
				st = R.play(st, c["from"], c["to"])
		expect(st["winner"] == 1, "%s gets past a wall of seven (%d in)" % [level, R.home_count(st, 1)])


func _true_reasons() -> void:
	for g in 6:
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + g
		var st := R.new_game([2, 3, 4, 6][g % 4], 0)
		while not R.is_over(st):
			var h := AI.hint(st)
			var goal := R.goal_of(st, st["turn"])
			var up: int = R.rows_left(goal, h["from"]) - R.rows_left(goal, h["to"])
			match h["kind"]:
				"room": expect(up > 0, "room is made only by going deeper")
				"hop", "tail": expect(h["closer"] == up and up > 0, "rows are rows")
				"setup":
					expect(h["hops"] <= 1, "a small move is small")
					var now := AI.cost(st["board"], st["turn"], goal)
					for m in R.all_moves(st):
						expect(now - AI.cost(R.moved(st["board"], m[0], m[1]), st["turn"], goal) < h["next"], "the move it opens beats every move open now")
				"step": _no_better_hop(st, h)
			var c := AI.choose(st, "steady" if rng.randf() < 0.5 else "gentle", rng)
			st = R.play(st, c["from"], c["to"])


## A game between two computer sides in which the sharp level likes a small move although a long hop is open.
func _false_step() -> void:
	var st := R.new_game(2, 0)
	for move in ("115-104 4-15 120-102 5-14 112-92 0-18 116-80 3-16 113-70 6-28 104-60 7-29 92-51 15-40 114-105 9-31 119-69 "
		+ "29-50 111-89 18-43 102-77 16-41 60-0 41-79 89-66 40-61 80-15 31-54 70-52 14-39 117-114 28-49 114-92 39-60 "
		+ "105-40 43-64 51-6 50-70 69-28 61-80 92-51 2-4 52-2 70-91 51-41 1-3 41-5 79-104 15-7 4-15 77-56 80-103 "
		+ "66-57 3-14 56-3 91-111 57-58 8-16 28-8 14-27 3-1 16-39 118-115 27-50 115-102 49-67 58-49 50-70 102-90 "
		+ "104-115 90-79 60-81 49-28 64-73 28-29 111-118 40-4 70-93 29-16 15-28 16-3 81-106 79-69 39-49 69-59 49-69 "
		+ "59-50 28-40").split(" "):
		var holes: PackedStringArray = move.split("-")
		var was: int = st["log"].size()
		st = R.play(st, int(holes[0]), int(holes[1]))
		expect(st["log"].size() == was + 1, "%s is legal" % move)
	var h := AI.hint(st)
	expect(h["kind"] != "step", "a hint does not say that no better hop is open when one is")


## "No better hop is open" is said only when that is so. A hole left lately does not count: going back gains nothing.
func _no_better_hop(st: Dictionary, h: Dictionary) -> void:
	var goal := R.goal_of(st, st["turn"])
	var now := AI.cost(st["board"], st["turn"], goal)
	var left := AI._left_lately(st, st["turn"])
	for m in R.all_moves(st):
		if R.distance(m[0], m[2][1]) != 2 or left.has(m[1]) or R.rows_left(goal, m[1]) >= R.rows_left(goal, m[0]):
			continue
		var gain := now - AI.cost(R.moved(st["board"], m[0], m[1]), st["turn"], goal)
		expect(gain <= h["gain"] + 0.06, "no hop open now is better than the step (%s after %d moves)" % [m[2], st["log"].size()])


## A settings tap does not throw a started game away without asking.
func _asks_first(s: Node) -> void:
	s.qa_mode("mid")
	var log_was: Array = s.st["log"].duplicate(true)
	for pick in ["Sides_2", "Level_sharp", "Short"]:
		s.sheets.open_menu()
		(s.sheet_layer.find_child(pick, true, false) as Button).pressed.emit()
		expect(s.st["log"] == log_was and s.sheet_layer.find_child("ConfirmSheet", true, false) != null, "%s asks before ending a game" % pick)
		(s.sheet_layer.find_child("KeepGame", true, false) as Button).pressed.emit()
		expect(s.st["log"] == log_was and s.data["n"] == 3, "and Keep keeps it")
		await process_frame
	s.sheets.open_menu()
	(s.sheet_layer.find_child("Sides_2", true, false) as Button).pressed.emit()
	(s.sheet_layer.find_child("StartNew", true, false) as Button).pressed.emit()
	expect(s.data["n"] == 2 and s.my_moves() == 0 and s.sheet_layer.get_child_count() == 0, "New game starts it")
	s.sheets.open_menu()
	(s.sheet_layer.find_child("Sides_4", true, false) as Button).pressed.emit()
	expect(s.data["n"] == 4 and s.sheet_layer.get_child_count() == 0, "with nothing to lose it does not ask")


func _old_reason(s: Node) -> void:
	s.qa_mode("hint")
	expect(s.why_text != "", "a hint has a reason")
	s.tap_hole(-1)
	expect(s.why_text == "", "the reason goes when the hint does")


func _back_key(s: Node) -> void:
	expect(not ProjectSettings.get_setting("application/config/quit_on_go_back"), "Android's Back does not quit by itself")
	s.sheets.open_menu()
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(s.sheet_layer.get_child_count() == 0, "Back closes a sheet")
	s.sheets.open_help()
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	s._unhandled_input(ev)
	expect(s.sheet_layer.get_child_count() == 0, "so does Escape")
	await process_frame


func _mid_turn(s: Node) -> void:
	s.qa_mode("mid")
	var backup := Save.backup(s.data)
	s.instant = false
	s._qa_moves(1)
	expect(s.busy and not s.can_undo() and s.live_holes().is_empty(), "nothing to tap or undo while the others move")
	expect(s.adopt_backup(backup), "a backup can be restored meanwhile")
	await create_timer(1.5).timeout
	expect(s.my_turn() and s.st["log"].size() == s.data["log"].size(), "and the game can be played")
	s._qa_moves(1)
	s.new_game()
	await create_timer(0.2).timeout
	var size: int = s.st["log"].size()
	await create_timer(4.0).timeout
	expect(s.my_turn() and s.st["log"].size() - size <= 3 and s.my_moves() == 0, "a new game during a flight drops the old moves")
	s.instant = true


func _end_under_sheet(s: Node) -> void:
	for seed_no in 30:
		s.qa_reset(3 + seed_no, 2, "sharp")
		var before: Dictionary = {}
		while not R.is_over(s.st):
			before = s.data.duplicate(true)
			before["log"] = s.st["log"].duplicate(true)
			s._qa_moves(1)
		if s.st["winner"] == 1:
			s.sheets.close_sheets()
			s._adopt(Save.clean(before))
			s.data["counted"] = false
			break
	s.sheets.close_sheets()
	s.result_waiting = false
	s.instant = false
	s.sheets.close_sheets()
	s._qa_moves(1)
	s.sheets.open_languages()
	for i in 60:
		if R.is_over(s.st):
			break
		await create_timer(0.1).timeout
	await create_timer(1.3).timeout
	expect(R.is_over(s.st) and s.sheet_layer.find_child("LanguageSheet", true, false) != null, "an open sheet is not replaced by the result")
	s.sheets.close_and_return()
	await process_frame
	expect(s.sheet_layer.find_child("ResultSheet", true, false) != null, "the result follows")
	s.instant = true
	s.new_game()
