extends SceneTree
## The real scene plays through its own methods: a refused tap, drawing, undo, lifting
## cards, refused melds, melds with a wild card, discarding with the computer replying,
## hints, saving and resuming mid-turn, a damaged save, the computer moving first, going
## out, a won game, the one-hand option, and a whole game to 5000.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(280.0)
	watchdog.timeout.connect(func() -> void:
		push_error("scene watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://canasta_v1.json", "user://canasta_v1.json.tmp"]:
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


func _tiles(scene: Node) -> Array:
	var out: Array = []
	for t in scene.board.tiles:
		if is_instance_valid(t):
			out.append(t)
	return out


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	expect(R.valid(scene.st) and scene.st["phase"] == "draw" and scene.st["turn"] == 0, "a hand is dealt and it is your turn to draw")
	expect(scene.coach_step == 0, "first launch starts the coach")
	expect(scene.status.text == scene.COACH[0], "the coach tells you to draw")
	# Cards in your hand cannot be discarded before drawing; the pile is refused when it cannot be taken.
	var before := R.key(scene.st)
	scene.tap_card(scene.st["hands"][0][0])
	scene.tap_card(scene.st["hands"][0][0])
	scene.key_btn.pressed.emit()
	expect(R.key(scene.st) == before, "nothing changes before you draw")
	scene.tap_discard()
	expect(R.key(scene.st) == before and scene.note != "", "a pile you cannot take says why: %s" % scene.note)
	# Draw, then undo, then draw again.
	scene.tap_stock()
	expect(scene.st["phase"] == "play" and (scene.st["hands"][0] as Array).size() >= 16 - (scene.st["reds"][0] as Array).size(), "drawing gives you a card")
	expect(scene.coach_step >= 1 and scene.can_undo(), "drawing advances the coach and allows undo")
	scene.tap_stock()
	expect(scene.note.begins_with("You drew"), "a second draw is refused: %s" % scene.note)
	scene.undo()
	expect(R.key(scene.st) == before and not scene.can_undo(), "undo takes the draw back exactly")
	scene.tap_stock()
	# Lift, unlift, refused meld.
	var hand: Array = scene.st["hands"][0]
	var a: int = hand[0]
	var b: int = hand[1]
	scene.tap_card(a)
	expect(scene.sel == [a] and scene.coach_step == 2, "tapping a card lifts it and advances the coach")
	scene.tap_card(a)
	expect(scene.sel.is_empty(), "tapping it again lets go")
	scene.tap_card(a)
	scene.tap_card(b)
	expect(scene.sel == [a, b] and scene.meld_btn.visible and scene.key_btn.disabled, "two lifted cards show Meld and keep Discard off")
	var key_a := R.key(scene.st)
	scene.meld()
	if R.rank(a) != R.rank(b) or scene.st["melds"][0].is_empty():
		expect(R.key(scene.st) == key_a and scene.note != "" and scene.sel.size() == 2, "two cards cannot make a group: %s" % scene.note)
	scene.undo()
	scene.tap_stock()
	# The hint after drawing shows a move and why.
	scene.hint()
	expect(scene.why_text != "" and (not scene.sel.is_empty() or not scene.hint_cards.is_empty()), "the hint shows cards and says why: %s" % scene.why_text)
	# Discard a legal card and the computer replies.
	scene._clear_marks()
	var pick := -1
	for c in scene.st["hands"][0]:
		if R.can_discard(scene.st, 0, c):
			pick = c
			break
	scene.tap_card(pick)
	var stock_n: int = (scene.st["stock"] as Array).size()
	scene.key_btn.pressed.emit()
	await _settle(2)
	expect(scene.st["turn"] == 0 and scene.st["phase"] in ["draw", "over"], "the computer replied and it is your turn again")
	if scene.st["phase"] == "draw":
		expect(not scene.can_undo(), "undo covers your own turn only")
		expect(scene.coach_step == 3, "the first discard finishes the coach")
		expect((scene.st["stock"] as Array).size() <= stock_n, "the stock did not grow")
		expect(scene.note.begins_with("Computer"), "the status says what the computer did: %s" % scene.note)
	# Save and resume mid-turn, with the undo still available.
	if scene.st["phase"] == "draw":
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
	else:
		scene.queue_free()
		await _settle(2)
	# A damaged save falls back to a fresh hand.
	var f := FileAccess.open("user://canasta_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"hand_no":3,"game":{"state":{"hands":[[1],[2]],"stock":[],"discard":[],"turn":0,"phase":"draw","taken":0,"number":3}}}}')
	f.close()
	var third := _fresh()
	await _settle(5)
	expect(R.valid(third.st) and third.hand_no == 3, "a damaged save falls back to a fresh hand")
	# The computer moves first on even hands.
	third.start_hand(4)
	await _settle(2)
	expect(third.st["turn"] == 0 and third.st["phase"] == "draw" and (third.st["discard"] as Array).size() >= 1, "when the computer deals first it has already played")
	expect(third.note.begins_with("Computer"), "the status says what it did: %s" % third.note)
	# A built table: tiles on both sides, melding a wild card onto a group, a canasta.
	third.qa_mode("table")
	await _settle(3)
	expect(_tiles(third).size() == 6, "both sides show three group tiles (%d)" % _tiles(third).size())
	var wild: int = -1
	for c in third.st["hands"][0]:
		if R.rank(c) == 1:
			wild = c
	third.sel = [wild]
	third.tap_meld(8)
	await _settle(2)
	expect(R.wild_count(third.st["melds"][0][1]["cards"]) == 2 and not wild in third.st["hands"][0], "a lifted wild card joins the group you tap")
	third.sel = [third.st["hands"][0][0]]
	third.tap_meld(8)
	expect(third.note != "", "a card of another rank is refused: %s" % third.note)
	third.undo()
	expect(wild in third.st["hands"][0], "undo takes the meld back")
	# Going out ends the hand and scores it.
	third.qa_mode("out")
	await _settle(4)
	expect(third.st["phase"] == "over" and third.st["result"]["out"] == 0, "going out ends the hand")
	expect(third.scores[0] > 1240 and third.sheet_layer.get_child_count() > 0, "the points are added and the sheet is open")
	expect(third.key_btn.visible and third.key_btn.text == "Next hand", "the key button offers the next hand")
	var hand_before: int = third.hand_no
	third.key_btn.pressed.emit()
	await _settle(3)
	expect(third.hand_no == hand_before + 1 and third.st["phase"] != "over", "the next hand starts")
	third.qa_mode("win")
	await _settle(3)
	expect(third.game_result() == 0 and third.games_won >= 1 and third.key_btn.text == "New game", "passing 5000 wins the game")
	third.key_btn.pressed.emit()
	await _settle(3)
	expect(third.scores == [0, 0] and third.st["phase"] != "over", "a new game resets the scores")
	# One hand only: the first hand decides the game.
	third.one_hand = true
	third.qa_mode("out")
	await _settle(3)
	expect(third.game_result() >= 0 and third.key_btn.text == "New game", "in one-hand play the first hand ends the game")
	third.one_hand = false
	third.queue_free()
	await _settle(2)
	await _match()
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Plays whole hands through the scene until someone reaches 5000.
func _match() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.qa_reset(1)
	var hands := 0
	var guard := 0
	while scene.game_result() < 0 and guard < 4000:
		guard += 1
		if scene.st["phase"] == "over":
			hands += 1
			scene.sheets.close_sheets()
			var s_before: Array = scene.scores.duplicate()
			var over_game: bool = scene.game_result() >= 0
			scene.next_hand()
			expect(scene.scores == s_before or over_game, "starting a hand never changes the scores")
			continue
		scene.qa_play_moves(1)
	expect(scene.game_result() >= 0, "a whole game reaches 5000 (%d hands, scores %s)" % [hands, scene.scores])
	expect(R.valid(scene.st), "the table is valid at the end of the game")
	scene.queue_free()
	await _settle(2)
