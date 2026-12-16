extends SceneTree
## The real scene plays through its own methods: leading, a refused tap, drawing with undo,
## choosing between two ends, the computer's replies, hints, saving and resuming mid-turn, a
## damaged save, the computer leading, going out, a blocked round, both modes and a whole
## match to 100.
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
	for p in ["user://dominoes_v1.json", "user://dominoes_v1.json.tmp"]:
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


func tid(a: int, b: int) -> int:
	return R.tile_id(a, b)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	expect(R.valid(scene.st) and scene.st["phase"] == "play" and scene.st["turn"] == 0 and scene.st["chain"].is_empty(), "round 1 is dealt and you lead")
	expect(scene.coach_step == 0 and scene.status.text == "Tap any tile to lead.", "first launch starts the coach")
	expect(scene.board.ghost.visible and not scene.board.slot_l.visible, "an empty table shows the dashed lead outline")
	# Drawing before the first tile is refused.
	var before := R.key(scene.st)
	scene.tap_boneyard()
	expect(R.key(scene.st) == before and scene.warn != "", "the boneyard cannot be drawn from before the lead: %s" % scene.warn)
	# Lead with the first tile in your hand.
	var lead: int = scene.st["hands"][0][0]
	scene.tap_tile(lead)
	expect(scene.coach_step == 1, "leading advances the coach")
	expect(scene.st["turn"] == 0 and scene.st["phase"] in ["play", "over"], "the computer replied and it is your turn again")
	var in_chain := false
	for lk in scene.st["chain"]:
		in_chain = in_chain or lk["t"] == lead
	expect((scene.st["chain"] as Array).size() >= 2 and in_chain, "your tile is in the chain")
	expect(scene.note.begins_with("Computer"), "the status says what the computer did: %s" % scene.note)
	expect(scene.board.slot_l.visible and scene.board.slot_r.visible, "the open ends are shown")
	# Undo takes back your lead and the computer's reply together, back to the lead.
	var after_lead := R.key(scene.st)
	expect(scene.can_undo(), "undo takes back your play and the computer's reply")
	scene.undo()
	expect((scene.st["chain"] as Array).is_empty() and scene.st["turn"] == 0 and not scene.can_undo(), "undo returns you to the lead with the chain empty")
	scene.tap_tile(lead)
	expect(R.key(scene.st) == after_lead, "leading again with the same tile plays the same reply")
	# Crafted table: nothing fits, so you draw, with undo.
	scene._qa_table([[6, 6], [6, 0]], [[1, 2], [3, 3]], [[1, 1], [2, 4]], "draw")
	await _settle(2)
	expect(scene.can_draw_now() and scene.key_btn.visible and scene.key_btn.text == "Draw", "with nothing to play the Draw key appears")
	expect(scene.board.yard.lit and scene.status.text == "No match. Draw a tile.", "the boneyard lights up")
	var k0 := R.key(scene.st)
	scene.tap_tile(tid(1, 2))
	expect(R.key(scene.st) == k0 and scene.warn == "Nothing fits. Draw a tile.", "a tile that does not fit is refused with a reason")
	scene.tap_boneyard()
	expect((scene.st["hands"][0] as Array).size() == 3 and scene.can_undo(), "drawing gives a tile and Undo")
	scene.undo()
	expect(R.key(scene.st) == k0 and not scene.can_undo(), "undo takes the draw back exactly")
	scene.hint()
	expect(scene.hint_kind == "draw" and scene.why_text.contains("boneyard") and scene.board.yard.hinted, "the hint points at the boneyard")
	scene.key_btn.pressed.emit()
	expect((scene.st["hands"][0] as Array).size() == 3 and scene.coach_step == 3, "the Draw key draws and finishes the coach")
	# A tile in hand: drawing is refused.
	scene._qa_table([[6, 6], [6, 0]], [[6, 2], [3, 3]], [[1, 1]], "draw")
	var k1 := R.key(scene.st)
	scene.tap_boneyard()
	expect(R.key(scene.st) == k1 and scene.warn == "You have a tile to play.", "no drawing while you can play")
	expect(not scene.key_btn.visible, "no key button while a tile can be played")
	scene.hint()
	expect(scene.hint_kind == "play" and R.places(scene.st, scene.hint_tile).size() >= 1 and scene.why_text != "", "the hint lights a playable tile and says why")
	expect(scene.board.tile(scene.hint_tile).hinted, "the hinted tile wears its marker")
	# Two ends: choose a tile, then an end.
	scene._qa_table([[2, 5], [5, 4]], [[4, 2], [4, 4], [1, 5]], [[6, 6]], "draw")
	await _settle(2)
	expect(scene.board.tile(tid(4, 2)).lit and scene.board.tile(tid(4, 4)).lit and not scene.board.tile(tid(1, 5)).lit, "playable tiles are lit, others are not")
	scene.tap_tile(tid(1, 5))
	expect(scene.warn == "Needs a 2 or a 4." and scene.sel < 0, "an unplayable tile says what is needed: %s" % scene.warn)
	scene.tap_tile(tid(4, 2))
	expect(scene.sel == tid(4, 2) and scene.selected_places() == ["l", "r"], "a tile that fits both ends is chosen, not played")
	await _settle(2)
	expect(scene.board.slot_l.lit and scene.board.slot_r.lit and scene.status.text == "Tap a lit end.", "both ends light up")
	scene.tap_tile(tid(4, 2))
	expect(scene.sel < 0 and not scene.board.slot_l.lit, "tapping it again lets go")
	scene.tap_tile(tid(4, 2))
	scene.tap_end("l")
	expect(scene.st["chain"][0]["t"] == tid(4, 2) and scene.st["chain"][0]["l"] == 4 and scene.st["chain"][0]["r"] == 2, "the 4-2 went on the left, showing 4 then 2")
	expect(scene.st["turn"] == 0 or scene.st["phase"] == "over", "and the computer replied")
	# A tile that fits one end plays at once.
	scene._qa_table([[2, 5], [5, 4]], [[4, 6], [1, 1]], [[6, 6]], "draw")
	scene.tap_tile(tid(4, 6))
	expect(not tid(4, 6) in scene.st["hands"][0], "a tile with one place plays on a single tap")
	# Save and resume mid-turn, with undo available.
	scene._qa_table([[6, 6], [6, 0]], [[1, 2], [3, 3]], [[1, 1], [2, 4]], "draw")
	scene.tap_boneyard()
	scene.persist()
	var key_now := R.key(scene.st)
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(5)
	expect(R.key(again.st) == key_now, "the round resumes where it was left")
	expect(again.can_undo(), "undo survives a restart")
	again.queue_free()
	await _settle(2)
	# A damaged save falls back to a fresh round.
	var f := FileAccess.open("user://dominoes_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"round_no":3,"game":{"state":{"mode":"draw","number":3,"hands":[[1],[2]],"boneyard":[],"chain":[],"turn":0,"phase":"play","passes":0}}}}')
	f.close()
	var third := _fresh()
	await _settle(5)
	expect(R.valid(third.st) and third.round_no == 3 and (third.st["hands"][0] as Array).size() == 7, "a damaged save falls back to a fresh round")
	# The computer leads on even rounds.
	third.start_round(4)
	await _settle(2)
	expect(third.st["turn"] == 0 and (third.st["chain"] as Array).size() == 1, "when the computer leads it has already played")
	expect(third.note.begins_with("Computer played"), "the status says what it did: %s" % third.note)
	# Going out.
	third.qa_mode("out")
	await _settle(4)
	expect(third.st["phase"] == "over" and third.st["result"]["kind"] == "domino" and third.st["result"]["winner"] == 0, "playing your last tile ends the round")
	expect(third.scores[0] == 30 and third.scores[1] == 0, "you score the pips in the computer's hand")
	expect(third.sheet_layer.get_child_count() > 0, "the round-end sheet is open")
	expect(third.key_btn.visible and third.key_btn.text == "Next round" and third.status.text.begins_with("You went out"), "the key button offers the next round")
	var round_before: int = third.round_no
	third.key_btn.pressed.emit()
	await _settle(3)
	expect(third.round_no == round_before + 1 and third.st["phase"] == "play", "the next round starts")
	# Blocked round in block mode.
	third.qa_mode("block")
	await _settle(3)
	expect(third.st["mode"] == "block" and not third.board.yard.visible, "block mode has no boneyard")
	expect(third.can_pass_now() and third.key_btn.text == "Pass" and third.status.text == "No tile fits. Pass.", "with nothing to play you pass")
	third.key_btn.pressed.emit()
	await _settle(3)
	expect(third.st["phase"] == "over" and third.st["result"]["kind"] == "block" and third.st["result"]["winner"] == 1, "both passing blocks the round")
	expect(third.scores[1] == 1 and third.status.text.begins_with("Blocked"), "the lower hand scores the difference: %s" % third.status.text)
	# Mode switch starts a new game.
	third.set_mode("draw")
	await _settle(2)
	expect(third.st["mode"] == "draw" and third.scores == [0, 0] and third.board.yard.visible, "switching to Draw starts a new game")
	third.set_mode("sideways")
	expect(third.st["mode"] == "draw", "an unknown mode is ignored")
	# Winning the match.
	third.qa_mode("win")
	await _settle(3)
	expect(R.match_winner(third.scores) == 0 and third.games_won >= 1 and third.key_btn.text == "New game", "reaching 100 wins the game")
	third.key_btn.pressed.emit()
	await _settle(3)
	expect(third.scores == [0, 0] and third.st["phase"] != "over", "a new game resets the scores")
	third.queue_free()
	await _settle(2)
	await _match("draw")
	await _match("block")
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Plays whole rounds through the scene until someone reaches 100.
func _match(mode: String) -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.mode = mode
	scene.qa_reset(1)
	var rounds := 0
	var guard := 0
	while R.match_winner(scene.scores) < 0 and guard < 4000:
		guard += 1
		if scene.st["phase"] == "over":
			rounds += 1
			scene.sheets.close_sheets()
			var s_before: Array = scene.scores.duplicate()
			scene.next_round()
			expect(scene.scores == s_before or R.match_winner(s_before) >= 0, "starting a round never changes the scores")
			continue
		scene.qa_play_moves(1)
	expect(R.match_winner(scene.scores) >= 0, "%s: a whole match reaches 100 (%d rounds, scores %s)" % [mode, rounds, scene.scores])
	expect(R.valid(scene.st), "%s: the table is valid at the end of the match" % mode)
	scene.queue_free()
	await _settle(2)
