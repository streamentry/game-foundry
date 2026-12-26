extends SceneTree
## The real scene plays through its own methods: a refused tap, drawing and undo, playing
## with the computer replying, an 8 and the suit picker (and taking it back), hints, passing,
## saving and resuming mid-turn, a damaged save, 2 to 4 players, going out, and whole
## matches to 100 with each number of opponents. Also that the board fits the screen.
const R = preload("res://scripts/rules.gd")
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
	for p in ["user://crazy_eights_v1.json", "user://crazy_eights_v1.json.tmp"]:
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


func code(s: String) -> int:
	return R.SUITS.find(s.right(1)) * 13 + R.RANKS.find(s.left(s.length() - 1))


func _run() -> void:
	root.size = Vector2i(414, 896)
	await _fit()
	_clean()
	var scene := _fresh()
	await _settle(5)
	expect(R.valid(scene.st) and scene.players() == 2, "a two-player hand is dealt")
	expect(scene.coach_step == 0, "first launch starts the coach")
	# A table where only the 9 of hearts plays.
	scene.qa_table("9H 4S 7C KD", ["2C 3C 6S 6D 10D"], "5H")
	scene.render()
	await _settle(2)
	var before := R.key(scene.st)
	scene.tap_card(code("4S"))
	expect(R.key(scene.st) == before and scene.note.begins_with("Needs hearts"), "a card that does not match is refused with a reason: %s" % scene.note)
	scene.set_draw_any(false)
	scene.tap_stock()
	expect(R.key(scene.st) == before and scene.note != "", "with drawing by choice off, drawing while you can play is refused")
	expect(scene.undo_stack.is_empty() and not scene.can_undo(), "refused taps leave nothing to undo")
	scene.set_draw_any(true)
	scene.hint()
	expect(scene.hint_kind == "card" and scene.hint_card == code("9H") and scene.why_text != "", "the hint names the playable card and why")
	expect(scene.status.text == "Try the marked card.", "the status points at the mark")
	expect((scene.face(code("9H"))).lifted and (scene.face(code("4S"))).dimmed and (scene.face(code("9H"))).badge == "Try", "playable cards are raised, others dimmed, the hint is marked")
	scene.tap_card(code("9H"))
	await _settle(2)
	expect(R.top(scene.st) != code("9H") or scene.st["turn"] == 0, "the play went through and the computer replied")
	expect(scene.st["turn"] == 0 and scene.st["phase"] in ["play", "over"] and scene.note.begins_with("Computer"), "it is your turn again and the status says what the computer did: %s" % scene.note)
	expect(scene.coach_step == 1 and scene.undo_stack.is_empty(), "the first play advances the coach and ends undo")
	# Drawing and undo.
	scene.qa_table("4S 9C KD", ["2C 3C 6S 6D 10D"], "5H")
	scene.render()
	await _settle(2)
	before = R.key(scene.st)
	expect(scene.status.text.begins_with("No match"), "no match: the status points at the stock")
	scene.tap_stock()
	expect((scene.st["hands"][0] as Array).size() == 4 and scene.can_undo(), "drawing gives you a card and undo is available")
	scene.undo()
	expect(R.key(scene.st) == before and not scene.can_undo(), "undo takes the draw back exactly")
	var guard := 0
	while R.can_draw(scene.st, 0) and guard < 60:
		guard += 1
		scene.tap_stock()
	expect(not R.legal_plays(scene.st, 0).is_empty(), "drawing continues until something plays")
	while scene.can_undo():
		scene.undo()
	expect((scene.st["hands"][0] as Array).size() == 3 and R.key(scene.st) == before, "undo can take back every draw in the turn")
	# An 8: the suit picker, taking it back, and naming a suit.
	scene.qa_table("8S 4D 9C", ["2C 3C KS 6D 10D"], "KH")
	scene.render()
	await _settle(2)
	scene.tap_card(code("8S"))
	await _settle(3)
	expect(scene.st["phase"] == "suit" and scene.sheets.host.sheet_layer.get_child_count() > 0, "an 8 opens the suit picker")
	var suit_names := []
	for b in scene.sheet_layer.find_children("*", "Button", true, false):
		suit_names.append(str((b as Button).accessibility_name))
	expect(suit_names.size() >= 5, "the picker has four suits and a way back: %s" % [suit_names])
	expect(scene.status.text == "Name a suit for the 8.", "the status asks for a suit")
	scene.tap_card(code("9C"))
	expect(scene.st["phase"] == "suit", "other cards cannot be played while naming a suit")
	scene.tap_stock()
	expect(scene.st["phase"] == "suit", "you cannot draw while naming a suit")
	scene.undo()
	await _settle(2)
	expect(scene.st["phase"] == "play" and code("8S") in scene.st["hands"][0] and scene.sheet_layer.get_child_count() == 0, "taking the 8 back returns it to your hand")
	scene.tap_card(code("8S"))
	await _settle(3)
	scene.choose_suit(R.SUITS.find("D"))
	await _settle(2)
	expect(R.top(scene.st) == code("8S") or scene.st["turn"] == 0, "the 8 stays on the pile unless the computer covered it")
	expect(scene.st["turn"] == 0 and scene.sheet_layer.get_child_count() == 0, "naming a suit passes the turn and closes the picker")
	# Pass with a dry stock: both players are stuck, so the table is blocked.
	scene.qa_table("4S 9C", ["2C 3C"], "5H")
	scene.st["stock"] = []
	scene.render()
	await _settle(2)
	expect(R.can_pass(scene.st, 0) and scene.key_btn.visible and scene.key_btn.text == "Pass", "the Pass button appears when nothing can be done")
	scene.key_btn.pressed.emit()
	await _settle(3)
	expect(scene.st["phase"] == "over" and scene.st["result"]["kind"] == "blocked" and scene.st["result"]["winner"] == 1, "everyone passing blocks the table and the lowest hand wins")
	expect(scene.scores == [13, 0] and scene.status.text.begins_with("Blocked"), "the loser adds their cards: %s / %s" % [scene.scores, scene.status.text])
	scene.queue_free()
	await _settle(2)
	_clean()
	await _save_and_resume()
	await _players()
	await _win()
	await _matches()
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _save_and_resume() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.qa_table("4S 9C KD", ["2C 3C 6S 6D 10D"], "5H")
	scene.tap_stock()
	scene.persist()
	var key_now := R.key(scene.st)
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(5)
	expect(R.key(again.st) == key_now, "the hand resumes where it was left")
	expect(again.can_undo(), "undo survives a restart")
	again.queue_free()
	await _settle(2)
	# Resuming while naming a suit reopens the picker.
	_clean()
	var s2 := _fresh()
	await _settle(4)
	s2.qa_table("8S 4D 9C", ["2C 3C KS 6D 10D"], "KH")
	s2.tap_card(code("8S"))
	await _settle(2)
	s2.persist()
	s2.queue_free()
	await _settle(2)
	var s3 := _fresh()
	await _settle(6)
	expect(s3.st["phase"] == "suit" and s3.sheet_layer.get_child_count() > 0, "resuming mid-8 shows the suit picker again")
	s3.queue_free()
	await _settle(2)
	# A damaged save falls back to a fresh hand.
	var f := FileAccess.open("user://crazy_eights_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"hand_no":3,"game":{"state":{"players":2,"hands":[[1],[2]],"stock":[],"discard":[],"turn":0,"phase":"play","suit":0,"drew":0,"passes":0,"draw_one":false,"reshuffles":0,"number":3}}}}')
	f.close()
	var third := _fresh()
	await _settle(5)
	expect(R.valid(third.st) and third.hand_no == 3, "a damaged save falls back to a fresh hand")
	third.queue_free()
	await _settle(2)
	var g := FileAccess.open("user://crazy_eights_v1.json", FileAccess.WRITE)
	g.store_string('{"version":1,"state":{"opponents":"x","scores":["x"],"coach":{},"games_played":-5}}')
	g.close()
	var fourth := _fresh()
	await _settle(4)
	expect(R.valid(fourth.st) and fourth.opponents == 1 and fourth.scores.size() == 2, "a save of junk values still loads a clean game")
	fourth.queue_free()
	await _settle(2)
	_clean()


func _players() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	for n in [2, 3, 1]:
		scene.set_opponents(n)
		await _settle(3)
		expect(scene.players() == n + 1 and scene.scores.size() == n + 1 and R.valid(scene.st), "%d opponents: a valid table with %d scores" % [n, n + 1])
		expect((scene.st["hands"][0] as Array).size() >= (5 if n == 1 else 7) - 0, "%d opponents: you hold the right number of cards" % n)
		var seats := 0
		for p in scene.board.seat_panels:
			if (p as Control).visible:
				seats += 1
		expect(seats == n, "%d seats are shown" % n)
	scene.set_opponents(3)
	await _settle(3)
	expect(scene.pname(1) == "Ada" and scene.pname(3) == "Eli", "several opponents have names")
	scene.set_opponents(1)
	expect(scene.pname(1) == "Computer", "one opponent is the computer")
	scene.set_draw_one(true)
	expect(scene.st["draw_one"] == true and scene.draw_one, "the draw-one rule applies at once")
	scene.set_draw_one(false)
	scene.set_single(true)
	expect(scene.single, "one-hand-only is remembered")
	scene.set_single(false)
	scene.persist()
	var key_now := R.key(scene.st)
	var opp_now: int = scene.opponents
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(4)
	expect(again.opponents == opp_now and R.key(again.st) == key_now, "the opponent count and the table are saved")
	again.queue_free()
	await _settle(2)
	_clean()


func _win() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.qa_mode("win")
	await _settle(4)
	expect(scene.st["phase"] == "over" and scene.st["result"]["winner"] == 0, "going out ends the hand")
	expect(scene.scores[0] == 10 and scene.scores[1] > 100, "the others' cards are added to their score")
	expect(scene.games_won >= 1 and scene.key_btn.text == "New game", "the lowest total wins the match at 100")
	expect(scene.sheet_layer.get_child_count() > 0, "the end-of-hand sheet is open")
	scene.key_btn.pressed.emit()
	await _settle(3)
	expect(scene.scores == [0, 0] and scene.st["phase"] != "over", "a new game resets the scores")
	scene.queue_free()
	await _settle(2)
	_clean()


## Plays whole hands through the scene until someone reaches 100, for 1 to 3 opponents.
func _matches() -> void:
	for opp in [1, 2, 3]:
		_clean()
		var scene := _fresh()
		await _settle(4)
		scene.opponents = opp
		scene.qa_reset(1)
		var hands := 0
		var guard := 0
		while scene.match_over() == false and guard < 4000:
			guard += 1
			if scene.st["phase"] == "over":
				hands += 1
				scene.sheets.close_sheets()
				var before: Array = scene.scores.duplicate()
				scene.next_hand()
				expect(scene.scores == before, "starting a hand never changes the scores")
				continue
			scene.qa_play_moves(1)
			if scene.st["phase"] != "over" and not scene.my_turn() and not scene.busy:
				break
		expect(scene.match_over(), "%d opponents: a whole match reaches 100 (%d hands, scores %s)" % [opp, hands + 1, scene.scores])
		expect(R.valid(scene.st), "%d opponents: the table is valid at the end of the match" % opp)
		scene.queue_free()
		await _settle(2)
	_clean()


## Nothing visible may pass the screen edges on a phone, with the biggest hands too.
func _fit() -> void:
	# Check the strictest case: a canvas that is exactly the window size (no stretch),
	# narrower than any real phone canvas. One scene is reused so nothing is freed while
	# the window size changes.
	_clean()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var scene := _fresh()
	await _settle(4)
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		await _settle(3)
		for opp in [1, 3]:
			if scene.opponents != opp:
				scene.set_opponents(opp)
			for mode in ["launch", "many", "suit", "mid3" if opp == 3 else "mid"]:
				scene.qa_mode(mode)
				await _settle(4)
				var off := _off_screen(scene, size)
				expect(off.is_empty(), "%dx%d, %d opponents, %s: every control is on screen; %s" % [size.x, size.y, opp, mode, ", ".join(off.slice(0, 6))])
				var bad_backs := 0
				for fan in scene.board.seat_backs:
					for b in fan:
						if (b as Control).visible and (b as Control).size.x > 30.0:
							bad_backs += 1
				expect(bad_backs == 0, "%dx%d, %d opponents, %s: opponent cards are drawn at their small size" % [size.x, size.y, opp, mode])
				var top_face: Control = scene.face(R.top(scene.st))
				expect(is_equal_approx(top_face.size.x, scene.board.stock_card.size.x) and is_equal_approx(top_face.size.y, scene.board.stock_card.size.y), "%dx%d, %d opponents, %s: the stock and the pile card match in size" % [size.x, size.y, opp, mode])
	root.size = Vector2i(414, 896)
	await _settle(2)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	scene.queue_free()
	await _settle(2)
	_clean()


func _off_screen(scene: Node, size: Vector2i) -> Array[String]:
	var out: Array[String] = []
	var view: Rect2 = scene.get_viewport().get_visible_rect()
	for node in scene.find_children("*", "Control", true, false):
		var ctl := node as Control
		if not ctl.is_visible_in_tree() or ctl.size.x <= 0.0 or ctl is ScrollBar or ctl is ScrollContainer:
			continue
		if scene.fx_layer.is_ancestor_of(ctl) or ctl is ColorRect or ctl is TextureRect:
			continue
		var r := ctl.get_global_rect()
		if r.position.x < -1.0 or r.end.x > view.size.x + 1.0 or r.position.y < -1.0 or r.end.y > view.size.y + 1.0:
			out.append("%s %s %s" % [ctl.get_class(), ctl.name, r])
	return out
