extends SceneTree
## Go back, on the real scene: a stuck table and a hint in a lost position both offer the way to
## the last position that can still be won, that position really is the last one, following the
## hints from there clears the deal, and the search never holds up a frame or outlives a move.
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const Advisor = preload("res://scripts/advisor.gd")
const Deals = preload("res://scripts/deals.gd")
const SAVE := "user://tripeaks_v1.json"
const ALL := 1 << 40
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: go back watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _frames(n: int = 3) -> void:
	for i in n:
		await process_frame


func _spawn(at_once: bool = true) -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = at_once
	root.add_child(s)
	return s


func _tap(scene: Node, m: Dictionary) -> void:
	if m["t"] == "draw":
		scene.board.stock_btn.pressed.emit()
	else:
		scene.face(scene.st["tab"][m["i"]]).pressed.emit()


## Plays like someone who always takes the card that turns most cards face up.
func _play_until_stuck(scene: Node) -> void:
	for m in R.autoplay(scene.st):
		_tap(scene, m)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _spawn()
	await _frames()
	var stuck_deals := 0
	var n := 0
	while stuck_deals < 12 and n < 60:
		n = Deals.next_after(n)
		scene.new_deal(n)
		_play_until_stuck(scene)
		if scene.done:
			expect(scene.back_moves() == 0 and not scene.board.back_btn.visible, "deal %d: a cleared deal offers no way back" % n)
			continue
		stuck_deals += 1
		var back: int = scene.back_moves()
		var history: Array = scene.undo_stack.duplicate()
		expect(back > 0 and scene.board.back_btn.is_visible_in_tree() and not scene.board.pips.visible, "deal %d: a stuck table shows Go back" % n)
		expect(scene.board.back_btn.text.contains(str(back)) and scene.key_btn.visible, "deal %d: it says how far, and Next deal is still there" % n)
		# It is the LAST winnable position: a fresh solver finds every later one lost.
		var judge := Solver.new(scene.start_st)
		var at := history.size() - back
		var later_lost := true
		for k in range(at + 1, history.size()):
			later_lost = later_lost and judge.search(history[k]["state"], ALL) == Solver.LOST
		expect(later_lost and judge.search(history[at]["state"], ALL) == Solver.WON, "deal %d: it is the last position that can be won" % n)
		# Taps that do nothing (a card that does not fit, the empty stock) leave the offer alone.
		for c in scene.st["tab"]:
			if c != -1:
				scene.face(c).pressed.emit()
		scene.board.stock_btn.pressed.emit()
		expect(scene.back_moves() == back and scene.board.back_btn.visible, "deal %d: a wrong tap does not take Go back away" % n)
		scene.board.back_btn.pressed.emit()
		expect(R.key(scene.st) == R.key(history[at]["state"]) and scene.moves == at and scene.undo_stack.size() == at, "deal %d: Go back restores that position" % n)
		expect(not scene.board.back_btn.visible and not scene.hint_move.is_empty() and scene.why_text.contains("way to win"), "deal %d: the winning move is lit and explained" % n)
		var guard := 0
		while not scene.done and guard < 60:
			guard += 1
			if scene.hint_move.is_empty():
				scene.hint()
			if scene.hint_move.is_empty():
				break
			_tap(scene, scene.hint_move)
		expect(scene.done, "deal %d: following the hints clears it" % n)
	expect(stuck_deals == 12, "twelve stuck deals were met (%d)" % stuck_deals)

	# A hint in a lost position: no hopeless card, a plain sentence, one tap back.
	scene.qa_mode("lost")
	scene.instant = true
	expect(not scene.stuck() and scene.hint_move.is_empty() and scene.back_moves() > 0, "a lost position offers the way back before it is stuck")
	expect(scene.status.text == "No way to win is left from here." and scene.why_text.contains("ends stuck"), "and says why")
	# Any move, undo or new deal withdraws the offer.
	scene.undo()
	expect(scene.back_moves() == 0 and not scene.board.back_btn.visible, "undo withdraws the offer")
	scene.hint()
	scene.new_deal(4)
	expect(scene.back_moves() == 0 and scene.hint_move.is_empty(), "a new deal withdraws it too")
	scene.go_back()
	expect(scene.moves == 0 and scene.deal_no == 4, "Go back without an offer does nothing")

	# Stuck, closed and opened again: the offer is still there.
	scene.new_deal(1)
	_play_until_stuck(scene)
	var before: int = scene.back_moves()
	scene.queue_free()
	await _frames()
	var again := _spawn()
	await _frames()
	expect(before > 0 and again.stuck() and again.back_moves() == before, "a stuck table reopens with the same way back (%d)" % before)
	again.queue_free()
	await _frames()

	# Real speed: the longest search is spread over frames and ends with the same answer.
	_clean()
	var live := _spawn(false)
	await _frames()
	live.new_deal(39)  # an old save can hold a deal that was never winnable
	live.hint()
	expect(live.advisor.busy and live.status.text == "Looking for a way to win.", "a long search says that it is looking")
	var worst := 0
	var frames := 0
	while live.advisor.busy and frames < 2000:
		frames += 1
		var t := Time.get_ticks_usec()
		live.advisor.step()
		worst = maxi(worst, Time.get_ticks_usec() - t)
	expect(frames > 5 and not live.advisor.busy, "the search took %d slices, the longest %.1f ms" % [frames, worst / 1000.0])
	print("slices=%d longest=%.1f ms" % [frames, worst / 1000.0])
	expect(live.advisor.lost and live.back_moves() == 0 and not live.hint_move.is_empty() and not live.why_text.contains("part of a way to win"), "a deal that was never winnable gets a card, with no promise")
	expect(live.why_text.contains("No way to win is left"), "and is told so")
	live.new_deal(41)
	live.hint()
	expect(live.advisor.busy, "another long search runs")
	for c in live.st["tab"]:
		if not R.can_play(live.st, live.locate(c)):
			live.face(c).pressed.emit()
			break
	expect(live.advisor.busy, "a wrong tap does not stop it")
	live.tap_stock()
	expect(not live.advisor.busy and live.hint_move.is_empty(), "a move stops it")
	await _frames(20)
	expect(live.hint_move.is_empty() and live.status.text != "Looking for a way to win.", "and no late answer arrives")
	live.queue_free()
	await _frames()
	_clean()
	print("test_go_back: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
