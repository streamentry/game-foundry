extends SceneTree
## The real scene plays through its own methods: a refused tap, drawing, undo, selecting,
## discarding with the computer replying, hints, saving and resuming mid-turn, a damaged
## save, the computer moving first, a knock with layoffs, gin, and a whole match to 100.
const R = preload("res://scripts/rules.gd")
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
	for p in ["user://gin_rummy_v1.json", "user://gin_rummy_v1.json.tmp"]:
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
	expect(R.valid(scene.st) and scene.st["phase"] == "draw" and scene.st["turn"] == 0, "a hand is dealt and it is your turn to draw")
	expect(scene.coach_step == 0, "first launch starts the coach")
	# Tapping a hand card before drawing is refused.
	var before := R.key(scene.st)
	scene.tap_card(scene.st["hands"][0][0])
	expect(R.key(scene.st) == before and scene.note != "", "a card tap before drawing changes nothing and says why")
	expect(scene.sel < 0, "nothing is selected")
	# Draw, then undo, then draw again.
	scene.tap_stock()
	expect((scene.st["hands"][0] as Array).size() == 11 and scene.st["phase"] == "discard", "drawing gives you 11 cards")
	expect(scene.coach_step == 1, "drawing advances the coach")
	expect(scene.can_undo(), "undo is available after a draw")
	scene.undo()
	expect(R.key(scene.st) == before and not scene.can_undo(), "undo takes the draw back exactly")
	scene.tap_stock()
	scene.undo()
	scene.tap_discard()
	var taken: int = scene.st["taken"]
	expect(taken >= 0 and taken in scene.st["hands"][0], "tapping the pile takes the upcard")
	scene.tap_card(taken)
	expect(scene.sel < 0 and scene.note != "", "the card just taken cannot be picked to discard")
	scene.undo()
	scene.tap_stock()
	# Select, deselect, and the deadwood count follows the selection.
	var hand: Array = scene.st["hands"][0]
	var pick: int = hand[0]
	scene.tap_card(pick)
	expect(scene.sel == pick and scene.coach_step == 2, "tapping a card selects it and advances the coach")
	expect(scene.shown_deadwood() == R.deadwood_without(hand, pick), "the deadwood count shows what you would keep")
	scene.tap_card(pick)
	expect(scene.sel < 0, "tapping it again lets go")
	scene.hint()
	expect(scene.hint_card >= 0 and R.can_discard(scene.st, 0, scene.hint_card) and scene.why_text != "", "the hint names a legal discard and why")
	var hinted: int = scene.hint_card
	scene.tap_card(hinted)
	expect(scene.sel == hinted, "the hinted card can be picked")
	var n_stock: int = (scene.st["stock"] as Array).size()
	scene.key_btn.pressed.emit()
	await _settle(2)
	expect(scene.st["turn"] == 0 and scene.st["phase"] in ["draw", "over"], "the computer replied and it is your turn again")
	if scene.st["phase"] == "draw":
		expect((scene.st["hands"][0] as Array).size() == 10 and (scene.st["hands"][1] as Array).size() == 10, "both hands are back to 10")
		expect(not scene.can_undo(), "undo covers your own turn only")
		expect(scene.coach_step == 3, "the first discard finishes the coach")
		expect((scene.st["stock"] as Array).size() <= n_stock, "the stock did not grow")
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
	var f := FileAccess.open("user://gin_rummy_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"hand_no":3,"game":{"state":{"hands":[[1],[2]],"stock":[],"discard":[],"turn":0,"phase":"draw","taken":-1,"number":3}}}}')
	f.close()
	var third := _fresh()
	await _settle(5)
	expect(R.valid(third.st) and third.hand_no == 3, "a damaged save falls back to a fresh hand")
	# The computer moves first on even hands.
	third.qa_reset(2)
	await _settle(2)
	expect(third.hand_no % 2 == 1, "qa_reset keeps you first")
	third.start_hand(4)
	await _settle(2)
	expect(third.st["turn"] == 0 and third.st["phase"] == "draw" and (third.st["discard"] as Array).size() >= 1, "when the computer deals first it has already played")
	expect(third.note != "" and third.note.begins_with("Computer"), "the status says what it did: %s" % third.note)
	# A knock with layoffs.
	third.qa_mode("knock")
	await _settle(4)
	expect(third.st["phase"] == "over" and third.st["result"]["kind"] == "knock", "knocking ends the hand")
	expect(third.scores[0] == third.st["result"]["points"] and third.scores[1] == 0, "the points go to you")
	expect(c_in(third, "4H") and c_in(third, "5H"), "the computer's 4H and 5H were laid off")
	expect(third.sheet_layer.get_child_count() > 0 and third.sheets.show_hand_end != null, "the hand-end sheet is open")
	expect(third.key_btn.visible and third.key_btn.text == "Next hand", "the key button offers the next hand")
	var hand_before: int = third.hand_no
	third.key_btn.pressed.emit()
	await _settle(3)
	expect(third.hand_no == hand_before + 1 and third.st["phase"] != "over", "the next hand starts")
	third.qa_mode("gin")
	await _settle(3)
	expect(third.st["result"]["kind"] == "gin" and third.st["result"]["points"] >= R.BONUS, "gin scores the bonus")
	third.qa_mode("win")
	await _settle(3)
	expect(R.match_winner(third.scores) == 0 and third.games_won >= 1 and third.key_btn.text == "New game", "reaching 100 wins the game")
	third.key_btn.pressed.emit()
	await _settle(3)
	expect(third.scores == [0, 0] and third.st["phase"] != "over", "a new game resets the scores")
	third.queue_free()
	await _settle(2)
	await _match()
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func c_in(scene: Node, code: String) -> bool:
	var c: int = R.SUITS.find(code.right(1)) * 13 + R.RANKS.find(code.left(code.length() - 1))
	return c in scene.st["result"]["laid"]


## Plays whole hands through the scene until someone reaches 100.
func _match() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.qa_reset(1)
	var hands := 0
	var guard := 0
	while R.match_winner(scene.scores) < 0 and guard < 3000:
		guard += 1
		if scene.st["phase"] == "over":
			hands += 1
			scene.sheets.close_sheets()
			var s_before: Array = scene.scores.duplicate()
			scene.next_hand()
			expect(scene.scores == s_before or R.match_winner(s_before) >= 0, "starting a hand never changes the scores")
			continue
		scene.qa_play_moves(1)
	expect(R.match_winner(scene.scores) >= 0, "a whole match reaches 100 (%d hands, scores %s)" % [hands, scene.scores])
	expect(R.valid(scene.st), "the table is valid at the end of the match")
	scene.queue_free()
	await _settle(2)
