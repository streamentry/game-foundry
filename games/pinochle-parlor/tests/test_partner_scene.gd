extends SceneTree
## The partners room on the real scene. Whole games are played only through controls that are on the
## screen and switched on, so a missing button would show as a game that cannot go on.
const A = preload("res://scripts/partners/auction.gd")
const SAVES := ["user://partners_v1.json", "user://partners_v1.json.tmp", "user://playtest_v1.json", "user://playtest_v1.json.tmp", "user://foundry_review_gate.json"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("FAIL: partner scene watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in SAVES:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	scene.set_reduced_motion(true)
	scene.room.instant = true
	scene.room._go_on()
	for i in 3:
		await process_frame
	return scene


func _shown(scene: Node, text: String) -> Button:
	for node in scene.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and not b.disabled and (b.text == text or b.accessibility_name == text):
			return b
	return null


func _press(scene: Node, text: String) -> bool:
	var b := _shown(scene, text)
	if b == null:
		return false
	b.pressed.emit()
	return true


func _run() -> void:
	_clean()
	root.size = Vector2i(375, 667)
	var scene: Node = await _open()
	var room = scene.room
	expect(scene.mode == "partners" and room.visible and not scene.scroll.visible, "a new player starts with partners")
	expect(room.status.text.begins_with("Bid what"), "the first tip shows at the first bid: " + room.status.text)

	# Two whole games through visible controls.
	var games := 0
	var tips := {}
	var steps := 0
	while games < 2 and steps < 4000:
		steps += 1
		var st: Dictionary = room.st
		if room.status.text.begins_with("Aces, tens") or room.status.text.begins_with("Raised cards"):
			tips[room.status.text] = true
		expect(int(st["turn"]) == 0 or st["phase"] in ["meld", "over"], "it is your move")
		var moved := false
		match st["phase"]:
			"bid": moved = _press(scene, "Pass") if steps % 3 else _press(scene, "Bid %d" % A.least_bid(st))
			"trump": moved = _press(scene, ["Spades", "Hearts", "Clubs", "Diamonds"][steps % 4])
			"meld": moved = _press(scene, "Play")
			"play":
				var legal := A.legal(st["hands"][0], st["trick"], st["trump"])
				for i in room.faces.size():
					if room.faces[i].is_visible_in_tree() and not room.faces[i].dimmed:
						expect(st["hands"][0][i] in legal, "a bright card may be played")
						room.faces[i].pressed.emit()
						moved = true
						break
			"over":
				var ended: bool = int(st["result"]["winner"]) >= 0
				games += int(ended)
				moved = _press(scene, "New game" if ended else "Next hand")
				if steps < 40:
					scene.sheets.close()
		if not moved:
			expect(false, "no control to go on with in %s" % st["phase"])
			break
	expect(games == 2, "two games end (%d steps)" % steps)
	expect(int(room.stats["games"]) == 2 and int(room.stats["hands"]) >= 4, "games are counted once")
	expect(tips.size() == 2, "the meld and card tips each appear")

	await _undo(scene)
	await _refusals(scene)
	await _resume(scene)
	await _modes(scene)
	_clean()
	print("partner scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _undo(scene: Node) -> void:
	var room = scene.room
	scene.qa_mode("p_play")
	var marks: Array = []
	for k in 5:
		if room.st["phase"] != "play":
			break
		marks.append(JSON.stringify(room.st))
		var legal := A.legal(room.st["hands"][0], room.st["trick"], room.st["trump"])
		room.tap_card(room.st["hands"][0].find(legal[0]))
	marks.reverse()
	for m in marks:
		expect(_press(scene, "Undo"), "Undo is on the screen")
		expect(JSON.stringify(room.st) == m, "Undo goes back exactly one of your cards")
	while _press(scene, "Undo"):
		pass
	expect(room.st["phase"] == "bid", "Undo reaches the first call")
	room.undo()
	expect(room.st["phase"] == "bid", "nothing before that")


func _refusals(scene: Node) -> void:
	var room = scene.room
	scene.qa_mode("p_play")
	var before := JSON.stringify(room.st)
	var refused := 0
	for i in room.st["hands"][0].size():
		if room.faces[i].dimmed:
			room.tap_card(i)
			refused += 1
			expect(JSON.stringify(room.st) == before and room.status.text.length() > 8, "a pale card stays and says why")
	expect(refused > 0, "some cards were refused")
	room.hint()
	expect(JSON.stringify(room.st) == before and room.status.text.begins_with("Try the") and room.why != "", "a hint changes nothing")
	scene.qa_mode("p_bid")
	var least := A.least_bid(room.st)
	room.step_bid(-10)
	expect(_shown(scene, "Bid %d" % least) != null, "the bid never goes below the least")
	room.step_bid(10)
	room.step_bid(10)
	expect(_press(scene, "Bid %d" % (least + 20)), "the bid can be raised")
	expect(int(room.st["bids"][0]) >= least + 20 or int(room.st["high"]) >= least + 20, "and is called")


func _resume(scene: Node) -> void:
	for state in ["p_bid", "p_trump", "p_meld", "p_play", "p_over"]:
		scene.qa_mode(state)
		scene.persist()
		var was: Dictionary = scene.room.st.duplicate(true)
		var again: Node = await _open()
		expect(again.mode == "partners", "%s: partners comes back" % state)
		for k in ["phase", "hands", "trick", "bids", "high", "score", "taken", "melds"]:
			expect(JSON.stringify(again.room.st[k]) == JSON.stringify(was[k]), "%s: %s comes back" % [state, k])
		expect(_shown(again, "Result" if state == "p_over" else ("Play" if state == "p_meld" else "Hint")) != null, "%s: the game can go on" % state)
		expect(int(again.room.stats["hands"]) == int(scene.room.stats["hands"]), "%s: nothing is counted twice" % state)
		again.free()
	scene.sheets.close()


func _modes(scene: Node) -> void:
	var room = scene.room
	scene.qa_mode("p_play")
	var kept := JSON.stringify(room.st)
	expect(_press(scene, "Menu") and _press(scene, "Two players"), "the menu switches the game")
	await process_frame
	expect(scene.scroll.visible and not room.visible and scene.sheet_layer.get_child_count() == 0, "two-hand is on the table")
	expect(_shown(scene, "Help") != null, "two-hand has its own ?")
	scene.score_melds()
	kept = JSON.stringify(room.st)
	var two: Array = scene.hands[0].duplicate()
	expect(_press(scene, "Menu") and _press(scene, "Four players"), "and back")
	expect(JSON.stringify(room.st) == kept and scene.hands[0] == two, "each game waits where it was left")
	# A new game asks first when there is something to lose.
	expect(_press(scene, "Menu") and _press(scene, "New game") and JSON.stringify(room.st) == kept, "New game asks before it drops a game")
	expect(_press(scene, "Keep playing") and JSON.stringify(room.st) == kept, "Keep playing keeps it")
	_press(scene, "Menu")
	_press(scene, "New game")
	expect(_press(scene, "New game") and JSON.stringify(room.st) != kept, "New game starts one")
	# A hand that ends behind an open sheet leaves the sheet alone.
	scene.qa_mode("p_play")
	scene.open_help()
	room.qa_play("over")
	expect(scene.sheets.help_root != null and _shown(scene, "Close") != null, "the help sheet stays open")
	scene.sheets.close()
	expect(_press(scene, "Result"), "the result is one tap away")
	scene.sheets.close()
	expect(room.meter.caption.text.contains("made") or room.meter.caption.text.contains("missed by"), "the bar says how it ended: " + room.meter.caption.text)
	scene.free()
	# A save from version 1.0 has no mode: that player keeps the two-hand game.
	var f := FileAccess.open("user://playtest_v1.json", FileAccess.READ)
	var old: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	old["state"].erase("mode")
	f = FileAccess.open("user://playtest_v1.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	var again: Node = await _open()
	expect(again.mode == "two" and again.scroll.visible and again.hands[0] == two, "a 1.0 player finds the old game as it was")
	again.free()
	# Damaged partner save: a new game, no crash.
	f = FileAccess.open("user://partners_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"phase":"play","dealt":[1,2,3,4]},"stats":{"hands":"x"}}')
	f.close()
	again = await _open()
	again.set_mode("partners")
	expect(again.room.st["phase"] in ["bid", "trump"], "a damaged save starts a new game")
	again.free()
