extends SceneTree
## The real scene plays whole hands through its own methods: calling trump (both
## rounds, going alone, the dealer's discard), legal play by hint, collecting
## tricks, scoring, saving and resuming a hand in progress.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("scene watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://euchre_v1.json", "user://euchre_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _play_hand(scene: Node) -> void:
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 300:
		guard += 1
		if scene.turn == 0 and scene.phase in ["call1", "call2"]:
			scene.hint()
			expect(scene.hint_call != null, "a calling hint answers")
			if scene.hint_call is String and scene.hint_call == "order":
				scene.order_up()
			elif scene.hint_call is int:
				scene.name_suit(scene.hint_call)
			elif scene.stuck():
				scene.name_suit((R.suit(scene.up) + 1) % 4)
			else:
				scene.pass_call()
		elif scene.phase == "discard":
			scene.hint()
			expect(scene.hint_card in scene.hands[0], "the discard hint is a card you hold")
			scene.tap_card(scene.hint_card)
			scene.tap_card(scene.hint_card)
		elif scene.phase == "play" and scene.turn == 0:
			var legal := R.legal(scene.hands[0], scene.trick, scene.trump)
			scene.hint()
			expect(scene.hint_card in legal, "the hint is a legal card")
			scene.tap_card(scene.hint_card)
			scene.tap_card(scene.hint_card)
		elif scene.phase == "trick":
			scene.collect()
		else:
			scene._pump()
	expect(guard < 300, "a hand finishes")


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 4:
		await process_frame
	# A deal where you call first, so the first-launch coach is the status line.
	var seed_try := 100
	while not (scene.phase == "call1" and scene.turn == 0) and seed_try < 160:
		scene.next_seed = seed_try
		scene.deal()
		seed_try += 1
	expect(scene.hands[0].size() == 5, "five cards dealt to you")
	expect(scene.coach_step == 0 and scene.status_text().contains("Order up"), "first launch coaches the call (%s)" % scene.status_text())
	scene.instant = true
	scene._pump()
	_play_hand(scene)
	expect(scene.phase == "hand_end", "the first hand ends")
	var total := 0
	for n in scene.result["tricks"]:
		total += n
	expect(total == 5 or (scene.alone_seat >= 0 and total == 5), "5 tricks were won")
	expect(scene.coach_step == 3, "the coach finished during the first hand (%d)" % scene.coach_step)
	# Illegal tap explains itself and plays nothing. The deals are fixed: in a rare one your partner goes
	# alone, you sit out, and the hand is over before it can be saved half way.
	for seed_no in range(200, 260):
		scene.next_seed = seed_no
		scene.next_hand()
		scene._pump()
		if scene.turn == 0 and scene.phase in ["call1", "call2"]:
			if scene.stuck():
				scene.name_suit((R.suit(scene.up) + 1) % 4)
			else:
				scene.pass_call()
		if scene.phase == "play" and scene.turn == 0 and not scene.trick.is_empty():
			break
	expect(scene.phase == "play" and scene.turn == 0, "a hand is under way and it is your turn")
	if scene.phase == "play" and scene.turn == 0 and not scene.trick.is_empty():
		var bad: Array = scene.hands[0].filter(func(c: int) -> bool: return not c in R.legal(scene.hands[0], scene.trick, scene.trump))
		if not bad.is_empty():
			scene.tap_card(bad[0])
			expect(bad[0] in scene.hands[0] and scene.status_text().contains("Follow"), "an illegal card stays and the reason shows")
	# Undo returns your last card.
	if scene.phase == "play" and scene.turn == 0:
		var before: int = scene.hands[0].size()
		scene.play_human(R.legal(scene.hands[0], scene.trick, scene.trump)[0])
		expect(scene.can_undo(), "undo is available after a play")
		scene.undo()
		expect(scene.hands[0].size() == before and scene.turn == 0, "undo gives the card back")
	# Save and resume mid-hand.
	var snap: Dictionary = scene.hand_snapshot()
	scene.persist()
	scene.queue_free()
	await process_frame
	var again: Node = load("res://scenes/main.tscn").instantiate()
	again.instant = true
	root.add_child(again)
	for i in 3:
		await process_frame
	expect(again.hands[0] == snap["hands"][0], "a relaunch resumes the same hand")
	_play_hand(again)
	expect(again.phase == "hand_end" or again.phase == "finished", "the resumed hand finishes")
	# Play on to the end of a short game.
	again.target = 5
	var hands_played := 0
	while again.phase != "finished" and hands_played < 60:
		again.next_hand()
		again._pump()
		_play_hand(again)
		hands_played += 1
	again.next_hand()
	expect(again.phase == "finished", "a short game reaches a winner (%d hands)" % hands_played)
	expect(again.games_played >= 1, "the game is recorded")
	again.queue_free()
	await process_frame
	_clean()
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
