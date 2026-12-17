extends SceneTree
## Undo stress: thousands of random player actions through the real scene. Every draw is
## undone before the kept draw, undo restores the exact table and hand order (also after a
## selection), a discard closes undo, refused taps change nothing, and the computer's
## replies resolve before it is your turn again.
const R = preload("res://scripts/rules.gd")
const SEED := 20261217
const MIN_ACTIONS := 1000
const MIN_UNDOS := 200
const MAX_STEPS := 60000

var checks := 0
var failures := 0
var actions := 0
var undos := 0
var draws := 0
var discards := 0
var knocks := 0
var hands := 0
var rng := RandomNumberGenerator.new()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("undo watchdog")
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
	scene.qa_reset(SEED)
	await _settle(2)
	rng.seed = SEED
	var steps := 0
	while (actions < MIN_ACTIONS or undos < MIN_UNDOS) and steps < MAX_STEPS:
		steps += 1
		if scene.st["phase"] == "over":
			hands += 1
			scene.next_hand()
			await _settle(1)
			expect(scene.st["phase"] == "draw" or scene.st["phase"] == "over", "a new hand is dealt")
			continue
		expect(scene.my_turn(), "the computer's reply resolves before it is your turn again")
		if not scene.my_turn():
			break
		_play_turn(scene)
	expect(actions >= MIN_ACTIONS, "at least %d random actions were applied (got %d)" % [MIN_ACTIONS, actions])
	expect(undos >= MIN_UNDOS, "at least %d undos were checked (got %d)" % [MIN_UNDOS, undos])
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_undo_stress: %d checks, %d failures (actions %d, undos %d, draws %d, discards %d, knocks %d, hands %d)" % [checks, failures, actions, undos, draws, discards, knocks, hands])
	quit(1 if failures > 0 else 0)


## One of your turns: draws that are each undone first, then the kept draw, then discard,
## knock, or an undo back to the draw phase (which the main loop starts again).
func _play_turn(scene: Node) -> void:
	for i in rng.randi_range(1, 3):
		_draw_and_undo(scene)
	var pre_key: String = R.key(scene.st)
	var pre_hand: Array = (scene.st["hands"][0] as Array).duplicate()
	_draw(scene, _pick_source(scene))
	while scene.my_turn() and scene.st["phase"] == "discard":
		var roll := rng.randf()
		if roll < 0.15 and scene.can_undo():
			_undo(scene, pre_key, pre_hand)
			return
		elif roll < 0.25:
			_refused_tap(scene)
		elif roll < 0.55 or scene.sel < 0:
			_select_random(scene)
		elif rng.randf() < 0.3 and R.can_knock(scene.st, 0, scene.sel):
			_knock(scene)
			return
		else:
			_discard_selected(scene)
			return


func _pick_source(scene: Node) -> String:
	var discard_ok: bool = R.can_draw(scene.st, 0, "discard")
	var stock_ok: bool = R.can_draw(scene.st, 0, "stock")
	if discard_ok and (not stock_ok or rng.randf() < 0.4):
		return "discard"
	return "stock"


func _draw(scene: Node, src: String) -> void:
	var top: int = (scene.st["discard"] as Array).back()
	if src == "discard":
		scene.tap_discard()
	else:
		scene.tap_stock()
	actions += 1
	draws += 1
	expect((scene.st["hands"][0] as Array).size() == 11 and scene.st["phase"] == "discard", "a draw gives you 11 cards and asks for a discard")
	if src == "discard":
		expect(scene.st["taken"] == top, "the pile gives up its upcard")


## Draws, sometimes selects a card, then undoes. The table must match the pre-draw state.
func _draw_and_undo(scene: Node) -> void:
	var pre_key: String = R.key(scene.st)
	var pre_hand: Array = (scene.st["hands"][0] as Array).duplicate()
	_draw(scene, _pick_source(scene))
	if rng.randf() < 0.5:
		_select_random(scene)
	expect(scene.can_undo(), "undo is offered after a draw")
	_undo(scene, pre_key, pre_hand)


func _undo(scene: Node, pre_key: String, pre_hand: Array) -> void:
	scene.undo()
	actions += 1
	undos += 1
	expect(R.key(scene.st) == pre_key, "undo restores the exact table (seed %d, hand %d)" % [SEED, scene.hand_no])
	expect((scene.st["hands"][0] as Array) == pre_hand, "undo restores your hand order (seed %d, hand %d)" % [SEED, scene.hand_no])
	expect(scene.sel == -1, "undo clears the selection")
	expect(not scene.can_undo(), "nothing is left to undo once the draw is taken back")
	expect(R.valid(scene.st), "the table is valid after undo")


func _select_random(scene: Node) -> void:
	var hand: Array = scene.st["hands"][0]
	scene.tap_card(hand[rng.randi_range(0, hand.size() - 1)])
	actions += 1


## A draw tap while discarding is refused and changes nothing.
func _refused_tap(scene: Node) -> void:
	var pre_key: String = R.key(scene.st)
	# tap_discard with a card selected would discard it, so the pile is only tapped with no selection.
	if scene.sel < 0 and rng.randf() < 0.5:
		scene.tap_discard()
	else:
		scene.tap_stock()
	actions += 1
	expect(R.key(scene.st) == pre_key, "a draw tap while discarding is refused and changes nothing")


func _discard_selected(scene: Node) -> void:
	var card: int = scene.sel
	scene.tap_discard()
	actions += 1
	discards += 1
	expect(not (card in scene.st["hands"][0]), "the selected card leaves your hand")
	expect((scene.st["hands"][0] as Array).size() == 10 or scene.st["phase"] == "over", "you hold 10 cards after a discard")
	expect(not scene.can_undo(), "undo stops at a discard")
	expect(scene.undo_stack.is_empty(), "the undo history is cleared by a discard")
	expect(scene.st["phase"] == "over" or (scene.st["phase"] == "draw" and scene.st["turn"] == 0), "the computer replied and it is your turn to draw")


func _knock(scene: Node) -> void:
	scene.knock()
	actions += 1
	knocks += 1
	expect(scene.st["phase"] == "over", "a knock ends the hand")
