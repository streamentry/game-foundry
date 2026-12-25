extends SceneTree
## Defects an independent review of 1.1.0 found by reading the code. Each check here failed
## before its fix: a hint for a card that does not exist, a wild-card hint that Meld refused,
## a foot message carried into another round, crown names that did not match Hand and Foot,
## and scores shown as "120.0" after a restart.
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
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: review fixes watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://canasta_v1.json", "user://canasta_v1.json.tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame

	# 1. Laid 15 of 90 points with nothing more to lay: no discard is legal, so Hint says Undo.
	for mode in ["classic", "foot"]:
		scene._qa_foot_table(0)
		scene.mode = mode
		scene.st["mode"] = mode
		var hand: Array = scene._qa_pick("4C 4D 4H KS QS 9D 6D", {})
		scene.st = R.normalised(scene.st)
		scene.st["melds"] = [[], []]
		scene.st["hands"][0] = hand
		scene.st["open_need"] = 90
		scene.sel = hand.slice(0, 3)
		scene.meld()
		expect(int(scene.st["laid"]) == 15 and AI.choose_discard(scene.st, 0) < 0, "%s: 15 points laid, no legal discard" % mode)
		scene.hint()
		expect(not scene.why_text.contains("Discard"), "%s: the hint names no card that is not there: %s" % [mode, scene.why_text])
		expect(scene.why_text.contains("Undo") and scene.why_text.contains("90"), "%s: it says to undo, and why: %s" % [mode, scene.why_text])
		expect(scene.status.text.contains("Undo"), "%s: the status line says so too: %s" % [mode, scene.status.text])

	# 2. A hint that lifts only wild cards for a group: the Meld button must carry it out.
	scene._qa_foot_table(0)
	var used := {}
	var six: Array = scene._qa_pick("9C 9D 9H 9S 9C 9D", used)
	var five: Array = scene._qa_pick("KS KH KD KC KS KH KD", used)
	scene.st["melds"][0] = [{"rank": 12, "cards": five}, {"rank": 8, "cards": six}]
	scene.st["hands"][0] = scene._qa_pick("2C 5D 7S QS", used)
	scene.hint()
	expect(scene.sel.size() == 1 and R.is_wild(scene.sel[0]) and scene.hint_rank == 8, "the hint lifts the wild card for the nines")
	scene.meld_btn.pressed.emit()
	expect(R.has_dirty(scene.st, 0), "tapping Meld lays it: %s" % scene.status.text)

	# 3. The foot message belongs to the round it happened in.
	scene.foot_next = true
	scene.start_hand(3)
	expect(not scene.foot_next, "a new round forgets the foot message")
	scene.foot_next = true
	scene.set_mode("classic" if scene.mode == "foot" else "foot")
	expect(not scene.foot_next, "so does switching games")

	# 4. Crowns are named as the game names them.
	for pair in [["foot", "clean canasta"], ["classic", "natural canasta"]]:
		if pair[0] == "foot":
			scene._qa_foot_table(1)
		else:
			scene._qa_table()
		scene.render()
		var names := ""
		for t in scene.board.tiles:
			names += str((t as Control).accessibility_name) + "|"
		expect(names.contains(pair[1]), "%s: the kings are a %s: %s" % [pair[0], pair[1], names])

	# 5. A finished hand reads the same after a restart.
	scene.qa_mode("foot_out")
	var back := R.normalised(JSON.parse_string(JSON.stringify(scene.st)))
	expect(str(back["result"]["sides"][0]["total"]) == str(scene.st["result"]["sides"][0]["total"]) and str(back["result"]["points"]) == str(scene.st["result"]["points"])
		and back["result"]["winner"] is int, "scores keep no decimals: %s" % [back["result"]["points"]])
	scene.queue_free()
	await process_frame
	_clean()
	print("review fixes checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
