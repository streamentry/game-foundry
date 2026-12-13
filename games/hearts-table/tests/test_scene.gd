extends SceneTree
## The real scene plays whole hands through its own methods: passing, legal play
## by hint, collecting tricks, scoring, saving and resuming a hand in progress.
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
	for p in ["user://hearts_v1.json", "user://hearts_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _play_hand(scene: Node) -> void:
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 200:
		guard += 1
		if scene.phase == "pass":
			scene.hint()
			expect(scene.pass_pick.size() == 3, "a pass hint picks three cards")
			scene.confirm_pass()
			expect(scene.hands[0].size() == 13 and scene.received.size() == 3, "you get three cards back")
		elif scene.phase == "play" and scene.turn == 0:
			var legal := R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick())
			scene.hint()
			expect(scene.hint_card in legal, "the hint is a legal card")
			scene.tap_card(scene.hint_card)
			scene.tap_card(scene.hint_card)
		elif scene.phase == "trick":
			scene.collect()
		else:
			scene._pump()
	expect(guard < 200, "a hand finishes")


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 4:
		await process_frame
	expect(scene.hands[0].size() == 13, "thirteen cards dealt to you")
	expect(scene.phase == "pass" and scene.coach_step == 0 and scene.status_text().contains("Tap three cards"), "first launch coaches the pass")
	# Picking: a fourth card is refused, tapping a picked card puts it back.
	var h0: Array = scene.hands[0]
	for i in 4:
		scene.tap_card(h0[i])
	expect(scene.pass_pick.size() == 3 and not h0[3] in scene.pass_pick, "only three cards can be picked")
	scene.tap_card(h0[0])
	expect(scene.pass_pick.size() == 2, "tapping a picked card puts it back")
	scene.tap_card(h0[0])
	scene.instant = true
	scene._pump()
	_play_hand(scene)
	expect(scene.phase == "hand_end", "the first hand ends")
	var total := 0
	for n in scene.result["taken"]:
		total += n
	expect(total == 26, "26 points were taken")
	expect(scene.scores[0] + scene.scores[1] + scene.scores[2] + scene.scores[3] in [26, 78], "scores add up")
	expect(scene.coach_step == 3, "the coach finished during the first hand (%d)" % scene.coach_step)
	# Illegal tap explains itself and plays nothing.
	scene.next_hand()
	expect(scene.pass_dir == R.RIGHT, "the second hand passes right")
	scene.hint()
	scene.confirm_pass()
	scene._pump()
	var guard := 0
	while guard < 20 and not (scene.phase == "play" and scene.turn == 0 and not scene.trick.is_empty()):
		guard += 1
		if scene.phase == "play" and scene.turn == 0:
			scene.play_human(R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick())[0])
		elif scene.phase == "trick":
			scene.collect()
		else:
			scene._pump()
	if scene.phase == "play" and scene.turn == 0 and not scene.trick.is_empty():
		var bad: Array = scene.hands[0].filter(func(c: int) -> bool: return not c in R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick()))
		if not bad.is_empty():
			scene.tap_card(bad[0])
			expect(bad[0] in scene.hands[0] and (scene.status_text().contains("Follow") or scene.status_text().contains("first trick")), "an illegal card stays and the reason shows")
	# Undo returns your last card.
	if scene.phase == "play" and scene.turn == 0:
		var before: int = scene.hands[0].size()
		scene.play_human(R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick())[0])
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
	again.target = 50
	var hands_played := 0
	while again.phase != "finished" and hands_played < 40:
		again.next_hand()
		again._pump()
		_play_hand(again)
		hands_played += 1
	again.next_hand()
	expect(again.phase == "finished", "a 50-point game reaches a winner (%d hands)" % hands_played)
	expect(again.games_played >= 1, "the game is recorded")
	expect(R.winner(again.scores, 50) >= 0, "someone won with the lowest score")
	again.queue_free()
	await process_frame
	_clean()
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
