extends SceneTree
## Stress test through the real scene: about 1,000 random human actions (draw, play a
## playable card, name a suit, undo, pass, and the occasional refused tap) across 2, 3 and
## 4 players with fixed seeds. The computers reply at once (instant). After every undo the
## table must equal the key captured just before the action it takes back; undo is never
## offered once the turn has passed to a computer; and the 52 cards stay in hands, stock and
## pile, each exactly once.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://crazy_eights_v1.json"
const SEEDS := [101, 2024, 77777, 31337, 9001]
const ACTIONS_PER_GAME := 67
const GUARD_PER_GAME := 5000

var checks := 0
var failures := 0
var actions := 0
var undos := 0
var refusals := 0
var plays := 0
var draws := 0
var passes := 0
var suits_named := 0
var hands_finished := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(300.0)
	watchdog.timeout.connect(func() -> void:
		push_error("undo stress watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	root.size = Vector2i(414, 896)
	_clean()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)
	for players in [2, 3, 4]:
		for seed_no in SEEDS:
			await _game(scene, players, seed_no)
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_undo_stress: %d checks, %d failures" % [checks, failures])
	print("undo_stress: %d actions (plays %d, draws %d, suits named %d, passes %d, undos %d, refused taps %d), %d hands finished" % [
		actions, plays, draws, suits_named, passes, undos, refusals, hands_finished])
	quit(1 if failures > 0 else 0)


func _game(scene: Node, players: int, seed_no: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no * 1000 + players
	scene.set_opponents(players - 1)
	scene.start_hand(rng.randi_range(1, 999999))
	# Draw-one games (odd seeds) are the only way a human can pass with cards still in the
	# stock, so both rules get covered.
	scene.set_draw_one(seed_no % 2 == 1)
	# Two games in three allow a draw by choice (1.1.0); the rest must still refuse it.
	scene.set_draw_any(seed_no % 3 != 0)
	await _settle(1)
	expect(scene.players() == players and R.valid(scene.st), "%d players: a valid table is dealt" % players)
	var shadow: Array = []
	var target: int = actions + ACTIONS_PER_GAME
	var guard := 0
	while actions < target and guard < GUARD_PER_GAME:
		guard += 1
		var st: Dictionary = scene.st
		if st["phase"] == "over":
			await _settle(2)
			scene.sheets.close_sheets()
			hands_finished += 1
			scene.next_hand()
			shadow.clear()
			expect(scene.undo_stack.is_empty() and R.valid(scene.st), "%d players: a new hand starts with nothing to undo" % players)
			await _settle(1)
			continue
		if scene.st["phase"] == "suit":
			await _settle(1)
		actions += 1
		_step(scene, shadow, rng, players)
	expect(actions >= target, "%d players, seed %d: the game used its action budget" % [players, seed_no])


func _step(scene: Node, shadow: Array, rng: RandomNumberGenerator, players: int) -> void:
	var st: Dictionary = scene.st
	var tag := "%d players" % players
	var pick := rng.randf()
	var before := R.key(st)
	var pre := int(scene.undo_stack.size())

	# Undo, when it is offered.
	if scene.can_undo() and pick < 0.2:
		var expected: String = shadow.pop_back()
		scene.undo()
		undos += 1
		expect(R.key(scene.st) == expected, "%s: undo restores the table from just before the action it takes back" % tag)
		expect(scene.undo_stack.size() == shadow.size(), "%s: the undo history matches what was recorded" % tag)
		_after(scene, tag)
		return
	# Undo when it is not offered does nothing.
	if not scene.can_undo() and pick > 0.97:
		scene.undo()
		expect(R.key(scene.st) == before, "%s: undo does nothing when it is not offered" % tag)
		_after(scene, tag)
		return

	if st["phase"] == "suit":
		if int(st["turn"]) != 0:
			expect(false, "%s: a suit is only asked of the human when it is their turn" % tag)
			return
		var s := rng.randi_range(0, 3)
		scene.choose_suit(s)
		suits_named += 1
		_record(scene, shadow, before, pre, true, "naming a suit", tag)
		return

	if int(st["turn"]) != 0 or st["phase"] != "play":
		expect(false, "%s: the computers hand the turn back to the human or end the hand" % tag)
		return

	var legal: Array = R.legal_plays(st, 0)
	var illegal: Array = []
	for c in st["hands"][0]:
		if not c in legal:
			illegal.append(c)

	if not legal.is_empty() and pick < 0.55:
		var c: int = legal[rng.randi_range(0, legal.size() - 1)]
		scene.tap_card(c)
		plays += 1
		_record(scene, shadow, before, pre, true, "playing a card", tag)
	elif not illegal.is_empty() and pick < 0.62:
		var bad: int = illegal[rng.randi_range(0, illegal.size() - 1)]
		scene.tap_card(bad)
		_record(scene, shadow, before, pre, false, "tapping an unplayable card", tag)
	elif (R.can_draw(st, 0) or (not legal.is_empty() and not scene.draw_any)) and (pick < 0.85 or legal.is_empty()):
		scene.tap_stock()
		if legal.is_empty() or scene.draw_any:
			draws += 1
			_record(scene, shadow, before, pre, true, "drawing", tag)
		else:
			_record(scene, shadow, before, pre, false, "drawing while a card plays", tag)
	elif R.can_pass(st, 0):
		scene.pass_turn()
		passes += 1
		_record(scene, shadow, before, pre, true, "passing", tag)
	elif not legal.is_empty():
		scene.tap_card(legal[0])
		plays += 1
		_record(scene, shadow, before, pre, true, "playing a card", tag)
	else:
		expect(false, "%s: the human is never stuck (no play, draw or pass)" % tag)


## Keeps the undo history in step with the game and checks the table after one action.
func _record(scene: Node, shadow: Array, before: String, pre: int, changes: bool, label: String, tag: String) -> void:
	var size := int(scene.undo_stack.size())
	if R.key(scene.st) == before:
		expect(not changes, "%s: %s should change the table" % [tag, label])
		expect(size == pre, "%s: a refused %s leaves the undo history alone" % [tag, label])
		refusals += 1
	else:
		expect(changes, "%s: %s was refused and still changed the table" % [tag, label])
		if size == 0:
			shadow.clear()
		elif size == pre + 1:
			shadow.append(before)
		else:
			expect(false, "%s: %s changed the undo history by %d" % [tag, label, size - pre])
			shadow.clear()
	expect(scene.undo_stack.size() == shadow.size(), "%s: after %s the undo history matches the record" % [tag, label])
	_after(scene, tag)


func _after(scene: Node, tag: String) -> void:
	var st: Dictionary = scene.st
	expect(not scene.busy, "%s: the computers have finished before the human acts" % tag)
	expect(_cards_ok(st), "%s: all 52 cards are in hands, stock or pile, each once" % tag)
	if int(st["turn"]) != 0 or st["phase"] == "over" or scene.busy:
		expect(not scene.can_undo(), "%s: undo is not offered once the turn has passed to a computer or the hand is over" % tag)
	if not scene.my_turn():
		# Naming a suit keeps the turn with the human while my_turn() is false (it
		# requires phase "play"), so undo is allowed there.
		expect(not scene.can_undo() or st["phase"] == "suit", "%s: undo follows the human's turn" % tag)


func _cards_ok(st: Dictionary) -> bool:
	var seen := {}
	var count := 0
	for h in st["hands"]:
		for c in h:
			seen[c] = true
			count += 1
	for c in st["stock"]:
		seen[c] = true
		count += 1
	for c in st["discard"]:
		seen[c] = true
		count += 1
	if count != 52 or seen.size() != 52:
		return false
	for c in seen:
		if int(c) < 0 or int(c) > 51:
			return false
	return true
