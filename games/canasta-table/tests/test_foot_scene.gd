extends SceneTree
## Hand and Foot on the real scene: the switch beside Hint and in the menu, a parked game per
## mode that survives switching and a restart, a 1.0.0 save, the going-out strip, four rounds
## to a game, the help sheet's key, 44 pt targets and nothing past the edge at both phone
## sizes with Larger text, and the once-per-release review request.
const R = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/kit/display.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const SAVE := "user://canasta_v1.json"
const GATE := "user://foundry_review_gate.json"
var checks := 0
var failures := 0
var asked := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("FAIL: foot scene watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", GATE, GATE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 4) -> void:
	for i in n:
		await process_frame


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)
	return scene


func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = await _open()
	expect(scene.mode == R.CLASSIC and scene.mode_btn.visible and scene.mode_btn.text == "Hand and Foot", "a new player sees the Hand and Foot button beside Hint")
	scene.tap_stock()
	expect(not scene.mode_btn.visible, "the button leaves once play starts")
	var classic_key := R.key(scene.st)
	scene.set_mode(R.FOOT)
	await _settle()
	expect(scene.st["mode"] == R.FOOT and scene.st["hands"][0].size() == 11 and scene.st["feet"][0].size() == 11, "Hand and Foot deals eleven and eleven")
	expect(scene.title_sub.text == "Hand and Foot · round 1 of 4", "the header names the game and round")
	scene.tap_stock()
	expect(scene.st["hands"][0].size() == 13, "the stock gives two cards")
	scene.undo()
	expect(scene.st["hands"][0].size() == 11, "undo gives them back")
	scene.tap_stock()
	var foot_key := R.key(scene.st)
	scene.set_mode(R.CLASSIC)
	await _settle()
	expect(R.key(scene.st) == classic_key, "the classic game comes back as it was left")
	scene.queue_free()
	await _settle()
	scene = await _open()
	expect(R.key(scene.st) == classic_key, "and after a restart")
	scene.set_mode(R.FOOT)
	await _settle()
	expect(R.key(scene.st) == foot_key and scene.can_undo(), "the Hand and Foot game comes back too, with its undo")
	scene.queue_free()
	await _settle()

	# A save written by 1.0.0: no mode, no feet, no parked games.
	var old := R.deal(7, [600, 200])
	old.erase("mode")
	old.erase("feet")
	_write(SAVE, {"version": 1, "state": {"hand_no": 7, "scores": [600, 200], "coach": 3, "games_played": 2, "games_won": 1, "game": {"state": old, "undo": []}}})
	scene = await _open()
	expect(scene.mode == R.CLASSIC and scene.hand_no == 7 and scene.scores == [600, 200] and scene.st["hands"][0].size() == 15, "a 1.0.0 save opens where it was")

	# The strip and the foot.
	scene.qa_mode("foot")
	await _settle()
	expect(scene.board.goals.visible and scene.board.goals.done == [false, true, false], "the strip shows the clean canasta made, foot and dirty still open")
	expect(scene.board.goals.accessibility_name == "To go out: pick up your foot, clean canasta made, make a dirty canasta", "and says so: %s" % scene.board.goals.accessibility_name)
	var guard := 0
	scene.hint()
	scene.meld(scene.hint_rank)  # the three jacks
	var card: int = scene.AI.choose_discard(scene.st, 0)
	scene.sel = [card]
	scene._on_key()
	while R.foot_waiting(scene.st, 0) and scene.st["phase"] != "over" and guard < 40:
		guard += 1
		scene.qa_play_turn()
	expect(not R.foot_waiting(scene.st, 0), "following the hints picks up the foot")
	expect(scene.st["phase"] == "over" or scene.board.goals.done[0], "the strip checks it off")
	scene.qa_mode("foot_ready")
	expect(scene.board.goals.done == [true, true, true], "all three are checked when you may go out")

	# Four rounds make a game.
	scene.qa_mode("foot_launch")
	scene.one_hand = false
	for i in 4:
		expect(scene.round_no == i + 1 and scene.st["mins"] == [[50, 90, 120, 150][i], [50, 90, 120, 150][i]], "round %d has its own opening" % (i + 1))
		guard = 0
		while scene.st["phase"] != "over" and guard < 120:
			guard += 1
			scene.qa_play_turn()
			await process_frame
		expect(scene.st["phase"] == "over", "round %d is played to its end" % (i + 1))
		expect((scene.game_result() >= 0) == (i == 3), "the game ends after round four only (round %d)" % (i + 1))
		if i < 3:
			scene.next_hand()
	scene.next_hand()
	expect(scene.round_no == 1 and scene.scores == [0, 0], "a new game starts at round one")

	# Help explains the strip; the menu switches games.
	scene.qa_mode("foot_help")
	await _settle()
	var keys := ""
	for node in get_nodes_in_group("help_key"):
		keys += str((node as Control).accessibility_name) + "|"
	for wanted in ["clean canasta", "dirty canasta", "your foot is still face down", "that canasta is made", "two natural cards", "Red 3", "Star"]:
		expect(keys.contains(wanted), "the key explains: %s" % wanted)
	scene.qa_mode("foot_menu")
	await _settle()
	var to_classic: Button = scene.find_child("ModeButton", true, false)
	expect(to_classic != null and to_classic.text == "Play Classic Canasta", "the menu offers the other game")

	# Fit and targets.
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(scene)
		for size in [Vector2i(320, 568), Vector2i(375, 667), Vector2i(414, 896), Vector2i(844, 390)]:
			root.size = size
			for m in ["foot_launch", "foot", "foot_ready", "foot_mid"]:
				scene.qa_mode(m)
				scene.sheets.close_sheets()
				await _settle(3)
				var w: float = scene.get_viewport().get_visible_rect().size.x
				for node in scene.find_children("*", "Control", true, false):
					var c := node as Control
					if not c.is_visible_in_tree() or c is ScrollBar or c.size.x <= 0.0 or scene.fx_layer.is_ancestor_of(c):
						continue
					var rect := c.get_global_rect()
					if rect.end.x > w + 1.0 or rect.position.x < -1.0:
						expect(false, "%s %s large=%s: %s sticks out" % [m, size, large, c.name])
					if c is Button and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and not (c as Button).disabled and size.x >= 375:
						expect(rect.size.x >= 43.5 and rect.size.y >= 43.5, "%s %s: %s is %s" % [m, size, c.accessibility_name, rect.size])
				var you: Rect2 = Rect2(scene.board.you_red.position, scene.board.you_red.size)
				if scene.board.goals.visible and scene.board.you_red.visible:
					expect(scene.board.goals.position.x >= scene.board.you_red_count.position.x + 14.0, "%s %s: the strip clears the red 3s" % [m, size])
				expect(you.size.x > 0.0, "red 3 mark has a size")
	Display.set_large_text(false)
	Display.apply(scene)
	root.size = Vector2i(414, 896)

	# The review request: never before the third day, once per release, only at rest.
	scene.queue_free()
	await _settle()
	_clean()
	var today := ReviewBridge.local_day_ordinal()
	_write(GATE, {"count": 2, "days": 2, "day": today - 1, "attempt_day": 0, "release": 0})
	scene = await _open()
	scene.review = ReviewBridge.new(GATE, func() -> bool:
		asked += 1
		return true)
	scene.review.load_state()
	scene.at_rest()
	expect(asked == 0, "nothing is asked while a hand is in play")
	scene.qa_mode("foot_out")
	await _settle()
	expect(scene.st["phase"] == "over", "a round is finished")
	scene.at_rest()
	scene.at_rest()
	expect(asked == 1, "the third day's finished hand asks once (%d)" % asked)
	scene.queue_free()
	await _settle(2)
	_clean()
	Display.clear_saved()
	print("foot scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
