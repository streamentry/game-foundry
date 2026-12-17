extends SceneTree
## Undo and save/reload under random play: seeded random passes and legal plays over
## many hands in the real scene. Every undo must restore exactly the hand snapshot taken
## before the play that pushed it; undo must never cross a pass, a finished hand or a
## relaunch; every save and reload must bring back the same hand.
const R = preload("res://scripts/rules.gd")
const UNDO_DEPTH := 30  # mirrors main.gd UNDO_DEPTH
const MIN_ACTIONS := 1200
const MIN_UNDOS := 200
const MIN_RELOADS := 120
const MAX_GAMES := 80
const UNDO_CHANCE := 0.3
const RELOAD_CHANCE := 0.15
const SAVE_PATHS := ["user://hearts_v1.json", "user://hearts_v1.json.tmp"]
var checks := 0
var failures := 0
var actions := 0
var undos := 0
var reloads := 0
var hands_played := 0
var games := 0
var rng := RandomNumberGenerator.new()
# Snapshots the test expects on the undo stack, oldest first. Cleared wherever the
# game clears its own stack: a deal, a confirmed pass and a finished hand.
var model: Array = []


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: undo stress watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in SAVE_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _same(a: Variant, b: Variant) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)


func _shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = items[i]
		items[i] = items[j]
		items[j] = t


func _distinct(cards: Array) -> bool:
	var seen := {}
	for c in cards:
		seen[c] = true
	return seen.size() == cards.size()


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 4:
		await process_frame
	rng.seed = 20261217
	while (actions < MIN_ACTIONS or undos < MIN_UNDOS or reloads < MIN_RELOADS) and games < MAX_GAMES:
		games += 1
		scene.qa_reset(7000 + games)
		model.clear()
		_play_game(scene)
	scene.queue_free()
	await process_frame
	_clean()
	print("undo stress actions=%d undos=%d reloads=%d hands=%d games=%d checks=%d failures=%d" % [
		actions, undos, reloads, hands_played, games, checks, failures])
	quit(1 if failures > 0 else 0)


func _play_game(scene: Node) -> void:
	var guard := 0
	while scene.phase != "finished" and guard < 40:
		guard += 1
		_play_hand(scene)
		if scene.phase == "hand_end":
			hands_played += 1
			_check_hand_end(scene)
			# qa_reset seeds only the first deal of a game, so seed the next one here too.
			scene.next_seed = rng.randi_range(0, 1 << 30)
			scene.next_hand()
			model.clear()
			var fresh: bool = scene.phase == "pass" or scene.phase == "play" or scene.phase == "finished"
			expect(fresh, "a new hand or the finished game follows a hand end")
			expect(not scene.can_undo(), "undo is not available at the start of a hand")


func _play_hand(scene: Node) -> void:
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 200:
		guard += 1
		if scene.phase == "pass":
			_do_pass(scene)
		elif scene.phase == "play" and scene.turn == 0:
			_do_human_turn(scene)
		elif scene.phase == "trick":
			scene.collect()
			actions += 1
		else:
			scene._pump()
	expect(guard < 200, "a hand finishes within 200 steps")


func _check_hand_end(scene: Node) -> void:
	expect(not scene.can_undo(), "no undo once a hand has ended")
	var empty: Dictionary = scene.hand_snapshot()
	expect(empty.is_empty(), "a finished hand has no snapshot to undo to")
	var scores_before: Array = scene.scores.duplicate()
	scene.undo()
	expect(_same(scene.scores, scores_before) and scene.phase == "hand_end", "undo does nothing after a hand ends")


func _do_pass(scene: Node) -> void:
	expect(not scene.can_undo(), "no undo during a pass")
	var before: Dictionary = scene.hand_snapshot()
	scene.undo()
	expect(_same(scene.hand_snapshot(), before), "undo is refused during a pass")
	if rng.randf() < RELOAD_CHANCE:
		_reload(scene)
	if rng.randf() < 0.5:
		scene.hint()
	else:
		var order: Array = scene.hands[0].duplicate()
		_shuffle(order)
		for i in R.PASS_COUNT:
			scene.tap_card(order[i])
		scene.tap_card(order[R.PASS_COUNT])  # a fourth pick is refused and changes nothing
	actions += 1
	var picks: Array = scene.pass_pick.duplicate()
	expect(picks.size() == R.PASS_COUNT and _distinct(picks), "three distinct cards are picked to pass")
	var hand_before: int = scene.hands[0].size()
	scene.confirm_pass()
	actions += 1
	model.clear()
	expect(scene.hands[0].size() == hand_before and scene.received.size() == R.PASS_COUNT, "you get three cards back")
	expect(not scene.can_undo(), "a confirmed pass cannot be undone")
	expect(scene.undo_stack.is_empty(), "the undo history is cleared by a pass")


func _do_human_turn(scene: Node) -> void:
	var legal: Array = R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick())
	expect(not legal.is_empty(), "a human turn always has a legal card")
	if not model.is_empty() and rng.randf() < UNDO_CHANCE:
		_do_undo(scene)
		return
	if rng.randf() < RELOAD_CHANCE:
		_reload(scene)
		return
	var card: int = legal[rng.randi_range(0, legal.size() - 1)]
	var snap: Dictionary = scene.hand_snapshot()
	scene.play_human(card)
	actions += 1
	expect(not card in scene.hands[0], "a played card leaves the hand")
	if scene.phase == "hand_end" or scene.phase == "finished":
		# This play ended the hand, and the game clears its undo history with it.
		model.clear()
		expect(scene.undo_stack.is_empty(), "a finished hand clears the undo history")
		return
	model.append(snap)
	if model.size() > UNDO_DEPTH:
		model.pop_front()
	expect(scene.undo_stack.size() == model.size(), "the undo stack keeps %d snapshots at most (%d)" % [UNDO_DEPTH, scene.undo_stack.size()])


func _do_undo(scene: Node) -> void:
	var expected: Dictionary = model.pop_back()
	expect(scene.can_undo(), "undo is available after a play (undo %d)" % (undos + 1))
	scene.undo()
	undos += 1
	actions += 1
	var got: Dictionary = scene.hand_snapshot()
	expect(_same(got, expected), "undo restores the snapshot taken before the play (undo %d)" % undos)
	expect(scene.phase == "play" and scene.turn == 0, "after an undo it is your turn to play again")


## Saves the hand, then loads it the way a launch does: read the file, restore the hand,
## then let computer seats act. A relaunch starts with an empty undo history.
func _reload(scene: Node) -> void:
	var before: Dictionary = scene.hand_snapshot()
	var scores_before: Array = scene.scores.duplicate()
	scene.persist()
	scene.pending_hand = null
	scene._load()
	var restored: bool = scene._restore_hand(scene.pending_hand)
	scene._pump()
	reloads += 1
	actions += 1
	expect(restored, "a saved hand is restored on launch (reload %d)" % reloads)
	expect(_same(scene.hand_snapshot(), before), "a reload restores the same hand (reload %d)" % reloads)
	expect(_same(scene.scores, scores_before), "a reload restores the same scores")
	scene.undo_stack = []
	model.clear()
	expect(not scene.can_undo(), "undo history does not survive a relaunch")
