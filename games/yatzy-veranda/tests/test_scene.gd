extends SceneTree
## Scene checks on the real main scene: first launch, one real move through main's
## methods, save and resume, the Menu switch, undo, pass and play, Maren's paced turn
## (zero-length steps in headless runs), corrupt and old saves, and every QA mode.
const R = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")
const DieFace = preload("res://scripts/kit/die_face.gd")
const SAVE := "user://playtest_v1.json"

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in range(frames):
		await process_frame


func _scene() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	return s


func _run() -> void:
	_clear_save()
	var scene := _scene()
	await _settle(4)
	expect(scene.page != null and scene.page.get_child_count() > 2, "scene builds the page")
	expect(scene.coach == 0 and scene.coach_card.visible, "first launch shows the coach strip")
	expect(scene.slots.size() == 5 and scene.slots[0] is DieFace, "dice are die_face instances")
	expect(scene.roll_key.text == "Roll", "first key is Roll")

	# One real move: roll, keep one die, then score the best box through main's methods.
	scene.roll()
	expect(scene.dice.size() == 5 and scene.rolls == 1, "roll gives five dice and roll 1")
	expect(scene.coach == 1, "rolling advances the first coach step")
	scene.toggle_hold(0)
	expect(scene.held == 1 and scene.coach == 2, "keeping a die advances the second coach step")
	scene.toggle_hold(0)
	expect(scene.held == 0, "a second tap releases the die")
	var legal: Array = R.legal_boxes(scene.style, scene.dice, scene.cards[0])
	expect(legal.size() == 13, "a fresh Classic card offers all 13 boxes")
	var pick := String(Ai.best_box(scene.style, scene.dice, scene.cards[0])["box"])
	scene.score_box(pick, true)
	expect(scene.cards[0].has(pick) and scene.round_no == 1, "scoring fills the box and ends the turn")
	expect(scene.coach == 3, "scoring finishes the coach")
	expect(scene.dice.is_empty() and scene.last_dice.size() == 5, "dice stay on the tray after scoring")

	# Undo is available until the next roll, then it is gone.
	scene.undo_last()
	expect(not scene.cards[0].has(pick) and scene.dice.size() == 5, "undo restores the card and the dice")
	expect(scene.undo.is_empty(), "undo is used once")
	scene.roll()
	scene.undo_last()
	expect(scene.undo.is_empty(), "undo is gone after a new roll")

	# A zero asks first; a confirmed zero scores.
	if not scene.dice.is_empty():
		scene.score_box(pick, true)
	scene.roll()
	var zero_box := ""
	for b in R.boxes(scene.style):
		if R.gain(scene.style, b, scene.dice, scene.cards[0]) == 0 and R.legal(scene.style, b, scene.dice, scene.cards[0]):
			zero_box = b
			break
	if zero_box != "":
		scene.score_box(zero_box)
		expect(not scene.cards[0].has(zero_box), "an unconfirmed zero is not committed")
		scene.score_box(zero_box, true)
		expect(scene.cards[0].has(zero_box) and int(scene.cards[0][zero_box]) == 0, "a confirmed zero is committed")
	else:
		expect(true, "no zero box available in this roll")

	# Save and resume: a fresh scene picks up the same card and dice.
	scene.roll()
	scene.toggle_hold(1)
	var before_cards: Array = scene.cards.duplicate(true)
	var before_dice: Array = scene.dice.duplicate()
	var saved: Dictionary = scene.read_data()
	expect(int(saved.get("held", -1)) == 2 and int(saved.get("rolls", -1)) == 1, "mid-turn state is saved")
	scene.queue_free()
	await _settle(2)
	scene = _scene()
	await _settle(4)
	expect(scene.cards == before_cards, "a fresh scene resumes the saved card")
	expect(scene.dice == before_dice and scene.held == 2, "a fresh scene resumes the dice and kept die")

	# The Menu carries exactly one Reduce motion switch, plus the feedback switches.
	scene._open_menu(false)
	await _settle(2)
	expect(scene.find_children("ReduceMotionToggle", "CheckButton", true, false).size() == 1, "menu has exactly one Reduce motion switch")
	expect(scene.find_children("FeedbackSoundToggle", "", true, false).size() == 1, "menu adds the Sound switch")
	scene._close_sheets()
	await _settle(2)

	# QA modes run and reach their states.
	scene.qa_mode("mid")
	expect(scene.dice.size() == 5 and scene.held == 3 and scene.rolls == 2, "mid: two dice kept on the second roll")
	scene.qa_mode("yatzy")
	expect(scene.cards[0].get("yatzy") == 50, "yatzy: five alike scores the Yatzy box")
	scene.qa_mode("nordic")
	expect(scene.style == R.NORDIC and scene.cards[0].size() >= 4, "nordic: a mid-game Nordic card")
	await _settle(2)
	scene.qa_mode("menu")
	expect(scene.sheet_layer.get_child_count() > 0, "menu: the settings sheet is open")
	scene._close_sheets()
	scene.qa_mode("win")
	expect(scene.is_over() and scene.games >= 1, "win: the finished game is recorded")
	expect(int(scene.best[R.CLASSIC]) == R.total(R.CLASSIC, scene.cards[0]), "win: the best Classic score is saved")
	await _settle(2)
	scene.queue_free()
	await _settle(2)

	await _check_pass_and_play()
	await _check_maren()
	await _check_nordic_maren_timing()
	_check_saves()
	_clear_save()
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_pass_and_play() -> void:
	var scene := _scene()
	await _settle(4)
	scene.start_game(P.MODE_PASS, R.CLASSIC)
	expect(scene.names == ["Player 1", "Player 2"], "pass and play starts with two named players")
	scene.rename_player(0, "  Ada  ")
	expect(scene.names[0] == "Ada", "names are trimmed and editable")
	scene.roll()
	scene.score_box(String(Ai.best_box(scene.style, scene.dice, scene.cards[0])["box"]), true)
	expect(scene.turn == 1, "pass and play hands the turn to the second player")
	scene.roll()
	scene.score_box(String(Ai.best_box(scene.style, scene.dice, scene.cards[1])["box"]), true)
	expect(scene.turn == 0 and scene.round_no == 2, "turns alternate in pass and play")
	scene.queue_free()
	await _settle(2)


## Maren plays after the player's score. Headless runs use zero-length steps, so the
## whole turn resolves within a few frames without sleeping.
func _check_maren() -> void:
	var scene := _scene()
	await _settle(4)
	scene.start_game(P.MODE_MAREN, R.CLASSIC)
	scene.roll()
	scene.score_box(String(Ai.best_box(scene.style, scene.dice, scene.cards[0])["box"]), true)
	expect(scene.maren_on or scene.turn == 1, "Maren's turn starts after the player scores")
	var frames := 0
	while scene.maren_on and frames < 600:
		await process_frame
		frames += 1
	expect(not scene.maren_on, "Maren's turn finishes")
	expect(scene.turn == 0, "the turn returns to the player")
	expect(scene.cards[1].size() == 1, "Maren fills exactly one box per turn")
	expect(scene.note.begins_with("Maren scored"), "Maren narrates the score")
	scene.queue_free()
	await _settle(2)


## Decision time for Maren's hold choice on a cold cache (the budget is 150 ms).
func _check_nordic_maren_timing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var worst := 0
	for g in range(4):
		var card := {}
		var dice: Array = R.roll(rng, 5)
		var t0 := Time.get_ticks_usec()
		Ai.choose_hold(dice, 2, card, R.NORDIC, 5 + g)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
	var ms := worst / 1000.0
	print("maren_decision_worst_ms=%.1f" % ms)
	expect(ms < 150.0, "Maren decides within 150 ms (worst %.1f ms)" % ms)


func _check_saves() -> void:
	# A corrupt save starts a fresh game.
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	var scene := _scene()
	expect(scene.cards[0].is_empty() and scene.dice.is_empty(), "a corrupt save loads as a fresh game")
	scene.queue_free()
	# An old save without records still loads, with defaults for the new fields.
	f = FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": {"style": 0, "mode": 0, "cards": [{"ones": 2.0}, {}],
		"turn": 0, "dice": [], "held": 0, "rolls": 0, "round": 1, "games": "many"}}))
	f.close()
	scene = _scene()
	expect(int(scene.cards[0].get("ones", -1)) == 2 and scene.games == 0, "an old save loads with defaults")
	expect(scene.cards[0]["ones"] is int, "loaded card values are integers")
	scene.queue_free()


func _clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
