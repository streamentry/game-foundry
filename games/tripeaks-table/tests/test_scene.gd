extends SceneTree
## The real scene plays a deal through its own buttons: playing cards, turning the stock,
## illegal taps, undo, hint, saving and resuming mid-deal, a damaged save, a stuck deal
## and a cleared deal.
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const SAVE := "user://tripeaks_v1.json"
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
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


## Makes a move the way a finger would: tap the card, or tap the stock.
func _tap(scene: Node, m: Dictionary) -> void:
	if m["t"] == "draw":
		scene.board.stock_btn.pressed.emit()
	else:
		scene.face(scene.st["tab"][m["i"]]).pressed.emit()


func _spawn() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	return s


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _spawn()
	await _settle(5)
	expect(R.valid(scene.st) and R.cleared(scene.st) == 0, "a fresh deal is on the table")
	expect(scene.deal_no == 1 and scene.coach_step == 0, "the first run starts on deal 1 with the coach")
	# Cards that are face down or open are real buttons of at least 44 px.
	var small := 0
	for c in scene.st["tab"]:
		var f: Control = scene.face(c)
		if f.visible and (f.size.x < 44.0 or f.size.y < 44.0):
			small += 1
	expect(small == 0, "every peak card is at least 44 px wide and tall")
	# The stock.
	scene.board.stock_btn.pressed.emit()
	expect((scene.st["stock"] as Array).size() == 22 and scene.moves == 1, "tapping the stock turns a card")
	expect(scene.coach_step == 2, "turning the stock advances the coach")
	scene.undo()
	expect((scene.st["stock"] as Array).size() == 23 and scene.moves == 0, "undo puts the stock card back")
	# A covered card does nothing and says why.
	var key_now := R.key(scene.st)
	scene.face(scene.st["tab"][0]).pressed.emit()
	expect(R.key(scene.st) == key_now and scene.note != "", "tapping a covered card changes nothing and says why")
	# An open card that does not fit does nothing and says why.
	var wrong := -1
	for i in R.TAB:
		if R.exposed(scene.st, i) and not R.can_play(scene.st, i):
			wrong = i
			break
	if wrong >= 0:
		scene.note = ""
		scene.face(scene.st["tab"][wrong]).pressed.emit()
		expect(R.key(scene.st) == key_now and scene.note != "", "an open card that does not fit changes nothing and says why")
	else:
		expect(true, "every open card fits on this deal")
	# Hint is a legal move and has a reason.
	scene.hint()
	expect(not scene.hint_move.is_empty() and R.can_move(scene.st, scene.hint_move), "the hint is a legal move")
	expect(scene.why_text != "" and not scene.why_text.contains("!"), "the hint has a plain reason")
	expect(scene.status.text in ["Try the lit card.", "Try the stock."], "the status line points at the hint")
	var before: int = scene.moves
	_tap(scene, scene.hint_move)
	expect(scene.moves == before + 1 and scene.hint_move.is_empty(), "the hinted move was made by tapping")
	scene.undo()
	expect(scene.moves == before and R.key(scene.st) == key_now, "undo restores the exact state")
	# Play a stretch of the deal by taps, then save and resume.
	var path := Solver.solve(scene.st)
	expect(not path.is_empty(), "deal 1 can be cleared")
	for m in path.slice(0, 12):
		_tap(scene, m)
	var played := R.cleared(scene.st)
	expect(played > 0 and scene.moves == 12, "twelve taps made twelve moves (%d cleared)" % played)
	expect(scene.title_sub.text.contains("%d left" % (28 - played)), "the header counts the cards left")
	var key_mid := R.key(scene.st)
	var moves_mid: int = scene.moves
	var undo_depth: int = scene.undo_stack.size()
	scene.persist()
	scene.queue_free()
	await _settle(2)
	var again := _spawn()
	await _settle(5)
	expect(R.key(again.st) == key_mid and again.moves == moves_mid, "the deal resumes where it was left")
	expect(again.undo_stack.size() == undo_depth and again.can_undo(), "undo history survives a restart")
	again.undo()
	expect(again.moves == moves_mid - 1, "undo works after resuming")
	again.queue_free()
	await _settle(2)
	# A damaged save falls back to a fresh deal.
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"deal_no":3,"game":{"deal":3,"moves":1,"state":{"tab":[1,1],"stock":[],"waste":[],"run":0}}}}')
	f.close()
	var third := _spawn()
	await _settle(5)
	expect(R.valid(third.st) and third.deal_no == 3 and third.moves == 0, "a damaged save falls back to a fresh deal 3")
	var g := FileAccess.open(SAVE, FileAccess.WRITE)
	g.store_string("not json at all {{{")
	g.close()
	third.queue_free()
	await _settle(2)
	var fourth := _spawn()
	await _settle(5)
	expect(R.valid(fourth.st) and fourth.deal_no == 1, "an unreadable save starts deal 1")
	# A stuck deal offers Undo and Next deal.
	fourth.qa_mode("stuck")
	await _settle(4)
	expect(fourth.stuck() and not fourth.done, "the stuck deal is stuck")
	expect(fourth.key_btn.visible and fourth.key_btn.text == "Next deal", "a stuck deal offers Next deal")
	expect(fourth.can_undo() and not fourth.undo_btn.disabled, "a stuck deal still offers Undo")
	expect(fourth.status.text.split(" ", false).size() <= 10, "the stuck status is short")
	var moves_stuck: int = fourth.moves
	fourth.undo()
	expect(fourth.moves == moves_stuck - 1, "undo steps back out of a stuck deal")
	fourth.hint()
	expect(fourth.back_moves() > 0 and fourth.hint_move.is_empty(), "a hint in a lost position offers the way back, not a hopeless card")
	fourth.board.back_btn.pressed.emit()
	expect(not fourth.hint_move.is_empty() and R.can_move(fourth.st, fourth.hint_move), "after going back the hint is a legal move")
	# A cleared deal.
	fourth.qa_mode("win")
	await _settle(4)
	expect(fourth.done and R.won(fourth.st), "the deal is cleared")
	expect(fourth.games_won >= 1, "the win is recorded")
	expect(fourth.key_btn.visible and fourth.key_btn.text == "Next deal", "the key button offers the next deal")
	var deal_before: int = fourth.deal_no
	fourth.new_deal(deal_before + 1)
	expect(fourth.deal_no == deal_before + 1 and not fourth.done and R.cleared(fourth.st) == 0, "the next deal starts")
	# Drawing every stock card and playing nothing ends the deal stuck or leaves plays.
	var guard := 0
	while R.can_draw(fourth.st) and guard < 30:
		guard += 1
		fourth.board.stock_btn.pressed.emit()
	expect((fourth.st["stock"] as Array).is_empty() and fourth.moves == 23, "the stock turns 23 times")
	fourth.board.stock_btn.pressed.emit()
	expect(fourth.note != "" and fourth.moves == 23, "an empty stock says so and costs no move")
	fourth.queue_free()
	await _settle(2)
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
