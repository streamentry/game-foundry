extends SceneTree
## The daily deal on the real scene: the numbered deal is kept and comes back, a cleared day is
## remembered, a missed day costs nothing, and saves from 1.0.0 still open where they were.
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const Deals = preload("res://scripts/deals.gd")
const SAVE := "user://tripeaks_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: daily watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open(day: int) -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	s.today_override = day
	root.add_child(s)
	for i in 3:
		await process_frame
	return s


func _close(s: Node) -> void:
	s.queue_free()
	for i in 2:
		await process_frame


func _play(scene: Node, count: int) -> void:
	for m in Solver.solve(scene.start_st).slice(0, count):
		if m["t"] == "draw":
			scene.board.stock_btn.pressed.emit()
		else:
			scene.face(scene.st["tab"][m["i"]]).pressed.emit()


func _button(scene: Node, node_name: String) -> Button:
	return scene.sheet_layer.find_child(node_name, true, false) as Button


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = await _open(25)
	scene.new_deal(42)
	_play(scene, 5)
	var parked := R.key(scene.st)
	scene.sheets.open_menu()
	expect(_button(scene, "DailyButton").text == "Today's deal", "the menu offers today's deal")
	_button(scene, "DailyButton").pressed.emit()
	expect(scene.daily_day == 25 and scene.deal_no == Deals.daily(25) and scene.moves == 0, "today's deal is on the table")
	expect(scene.title_sub.text.begins_with("Daily deal") and scene.games_played == 0, "the header says so, and the numbered deal is not counted as given up")
	_play(scene, 7)
	await _close(scene)
	scene = await _open(25)
	expect(scene.daily_day == 25 and scene.moves == 7, "an open daily deal survives a restart")
	scene.restart_deal()
	_play(scene, 99)
	expect(scene.done and scene.daily_cleared == [25] and scene.daily_cleared_today(), "clearing it marks the day")
	expect(scene.games_played == 1 and scene.games_won == 1, "and counts one deal, won")
	scene.next_deal()
	expect(scene.daily_day == -1 and scene.deal_no == 42 and R.key(scene.st) == parked and scene.moves == 5, "Next deal brings the numbered deal back as it was")
	expect(scene.undo_stack.size() == 5 and scene.can_undo(), "with its undo history")
	scene.restart_deal()
	_play(scene, 99)
	expect(scene.done and scene.games_played == 2 and scene.games_won == 2, "the numbered deal still counts when it is finished")
	scene.play_daily()
	scene.next_deal()
	expect(scene.deal_no == 43, "after a finished deal the next number follows")
	# The menu during a daily deal: the way back to the numbered deal, and nothing that drops it.
	_play(scene, 4)
	var kept := R.key(scene.st)
	var counts := [scene.games_played, scene.games_won]
	scene.play_daily()
	_play(scene, 99)
	expect(scene.done and [scene.games_played, scene.games_won] == counts, "playing a cleared day again does not count twice")
	scene.restart_deal()
	scene.sheets.open_menu()
	expect(_button(scene, "PreviousButton") == null, "a daily deal has no previous deal")
	for b in scene.sheet_layer.find_children("*", "Button", true, false):
		if (b as Button).text == "Next deal":
			(b as Button).pressed.emit()
			break
	expect(scene.deal_no == 43 and R.key(scene.st) == kept and scene.moves == 4, "the menu brings the numbered deal back")
	# A deal already won and started over stays counted once, also around a daily deal.
	scene.restart_deal()
	_play(scene, 99)
	counts = [scene.games_played, scene.games_won]
	scene.restart_deal()
	scene.play_daily()
	scene.next_deal()
	_play(scene, 99)
	expect(scene.done and [scene.games_played, scene.games_won] == counts, "a replayed deal is not won twice")
	# Deal 1 has nothing before it: no button that would only wipe it.
	scene.new_deal(1)
	_play(scene, 3)
	scene.sheets.open_menu()
	expect(_button(scene, "PreviousButton") == null, "deal 1 offers no previous deal")
	scene.previous_deal()
	expect(scene.moves == 3, "and keeps its moves")
	scene.new_deal(43)
	await _close(scene)
	# Two weeks away.
	scene = await _open(40)
	expect(not scene.daily_cleared_today() and scene.daily_cleared == [25], "a new day is open, an old one stays cleared")
	scene.sheets.open_menu()
	var row: Control = scene.sheet_layer.find_child("WeekRow", true, false)
	expect(row != null and row.accessibility_name == "This week: 0 of 7 daily deals cleared", "the week row can be read aloud")
	for l in scene.sheet_layer.find_children("*", "Label", true, false):
		var t := (l as Label).text.to_lower()
		expect(not (t.contains("streak") or t.contains("missed")), "no pressure: %s" % t)
	# A daily deal of yesterday can be finished today, then today's is dealt.
	scene.sheets.close_sheets()
	scene.play_daily()
	scene.today_override = 41
	scene.play_daily()
	expect(scene.daily_day == 41 and scene.moves == 0, "after midnight today's deal is dealt")
	scene.next_deal()
	expect(scene.deal_no == 43, "and the numbered deal is still kept")
	await _close(scene)

	# A 1.0.0 save: no daily keys, 40 undo steps, and possibly a deal that cannot be won.
	var st := R.deal(39)
	var undo: Array = []
	for m in R.autoplay(st).slice(0, 6):
		undo.append({"state": st, "moves": undo.size()})
		st = R.apply(st, m)
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "state": {"deal_no": 39, "coach": 3, "reduced_motion": true, "four_colour": true,
		"games_played": 9, "games_won": 4, "best_moves": 40, "recorded": false,
		"game": {"deal": 39, "state": st, "moves": 6, "done": false, "undo": undo}}}))
	file.close()
	scene = await _open(3)
	expect(scene.deal_no == 39 and scene.moves == 6 and scene.undo_stack.size() == 6 and R.key(scene.st) == R.key(st), "a 1.0.0 game opens where it was")
	expect(scene.four_colour and scene.games_won == 4 and scene.best_moves == 40 and scene.lang == "" and scene.daily_day == -1, "with its settings and record")
	scene.next_deal()
	expect(scene.deal_no == 40, "and goes on to a winnable deal")
	await _close(scene)
	# A save whose cards do not belong to its deal number is not trusted.
	file = FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "state": {"deal_no": 8, "coach": 3, "daily_cleared": "x", "home_game": 4, "lang": 9,
		"game": {"deal": 8, "state": R.deal(9), "moves": 2, "done": false, "undo": []}}}))
	file.close()
	scene = await _open(3)
	expect(scene.deal_no == 8 and scene.moves == 0 and R.key(scene.st) == R.key(R.deal(8)), "a mixed-up save starts its deal afresh")
	await _close(scene)
	_clean()
	print("test_daily: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
