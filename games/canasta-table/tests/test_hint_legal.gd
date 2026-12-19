extends SceneTree
## Hints are never refused. For 60 seeded hands the player's turns follow hint() output
## only. Draw hint: tap the stock, or the lit cards then the pile. Meld hint: the lit group
## (or Meld for a new group). Discard hint: tap the lit card, then Discard (key button or
## the pile slot). Every hint must change the state with no refusal shown, and each
## why-text must be non-empty and at most 14 words.
const R = preload("res://scripts/rules.gd")
const HANDS := 60
const TURNS := 12
const WHY_MAX := 14
const SAVE := "user://canasta_v1.json"
var checks := 0
var failures := 0
var hint_count := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(110.0)
	watchdog.timeout.connect(func() -> void:
		push_error("hint watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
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


func _meld_cards(scene: Node) -> int:
	var n := 0
	for m in scene.st["melds"][0]:
		n += (m["cards"] as Array).size()
	return n


func _accepted_note(note: String) -> bool:
	return note == "" or note.begins_with("Computer") or note in ["Red 3 set aside.", "You took the pile.", "Canasta."]


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = _fresh()
	await _settle(5)
	var turns_total := 0
	var hands_played := 0
	for seed_no in range(1, HANDS + 1):
		await _settle(1)
		scene.qa_reset(seed_no)
		var turns := 0
		var guard := 0
		while turns < TURNS and scene.st["phase"] != "over" and guard < 300:
			guard += 1
			if not scene.my_turn():
				expect(false, "it is your turn when a hint is due (seed %d)" % seed_no)
				break
			scene.hint()
			hint_count += 1
			var why: String = str(scene.why_text).strip_edges()
			var words: int = why.split(" ", false).size()
			expect(why != "" and words <= WHY_MAX, "the hint says why in at most %d words (seed %d, %d words): %s" % [WHY_MAX, seed_no, words, why])
			if scene.st["phase"] == "draw":
				_draw_hint(scene, seed_no)
			elif _play_hint(scene, seed_no):
				turns += 1
		turns_total += turns
		hands_played += 1
	expect(hands_played == HANDS, "all %d hands were played (%d)" % [HANDS, hands_played])
	expect(turns_total >= HANDS * 2, "the hints carried real turns (%d turns)" % turns_total)
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_hint_legal: %d checks, %d failures (%d hands, %d turns, %d hints)" % [checks, failures, hands_played, turns_total, hint_count])
	quit(1 if failures > 0 else 0)


## Follows a draw hint: stock, or the lit cards and then the pile.
func _draw_hint(scene: Node, seed_no: int) -> void:
	var hand_before: int = (scene.st["hands"][0] as Array).size()
	var pile: String = scene.hint_pile
	var lit: Array = scene.hint_cards.duplicate()
	if pile == "pile":
		for c in lit:
			scene.tap_card(c)
		scene.tap_discard()
	else:
		scene.tap_stock()
	var hand_after: int = (scene.st["hands"][0] as Array).size()
	var taken: bool
	if pile == "pile":
		# Taking the pile empties it; the hand may shrink when two hand cards go down with the top card.
		taken = scene.st["phase"] == "play" and (scene.st["discard"] as Array).is_empty()
	else:
		taken = scene.st["phase"] == "play" and hand_after > hand_before
	expect(taken, "the %s hint is accepted (seed %d): %s" % [pile if pile != "" else "stock", seed_no, scene.note])
	expect(_accepted_note(scene.note), "the draw hint shows no refusal (seed %d): %s" % [seed_no, scene.note])


## Follows a play hint. Returns true when the hint ended the turn with a discard.
func _play_hint(scene: Node, seed_no: int) -> bool:
	var hand_before: int = (scene.st["hands"][0] as Array).size()
	var melds_before := _meld_cards(scene)
	if not scene.sel.is_empty():
		# Meld hint: the lit cards are selected; tap their group, or Meld for a new group.
		var rank: int = scene.hint_rank
		if rank >= 0:
			scene.tap_meld(rank)
		else:
			scene.meld()
		var hand_now: int = (scene.st["hands"][0] as Array).size()
		expect(hand_now < hand_before and _meld_cards(scene) > melds_before, "the meld hint is accepted (seed %d): %s" % [seed_no, scene.note])
		expect(_accepted_note(scene.note), "the meld hint shows no refusal (seed %d): %s" % [seed_no, scene.note])
		return false
	var lit: Array = scene.hint_cards.duplicate()
	expect(lit.size() == 1, "a discard hint lights exactly one card (seed %d)" % seed_no)
	if lit.is_empty():
		return false
	scene.tap_card(lit[0])
	if seed_no % 2 == 0:
		scene.tap_discard()
	else:
		scene.key_btn.pressed.emit()
	var hand_now: int = (scene.st["hands"][0] as Array).size()
	expect(scene.st["phase"] == "over" or hand_now == hand_before - 1, "the discard hint is accepted (seed %d): %s" % [seed_no, scene.note])
	expect(_accepted_note(scene.note), "the discard hint shows no refusal (seed %d): %s" % [seed_no, scene.note])
	return true
