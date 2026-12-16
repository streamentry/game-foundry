extends SceneTree
## This game's hand ledger on the real scene: one entry per finished hand, the
## entries add up to the scores, the menu lists the newest first, a new game clears
## it, it survives a relaunch, malformed entries are skipped, and the ledger keeps
## its newest 40 hands both when loaded and when a hand is added.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://euchre_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("ledger watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _new_scene(instant_mode: bool) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = instant_mode
	root.add_child(scene)
	return scene


func _entry(i: int) -> Dictionary:
	return {"hand": i, "trump": i % 4, "maker_team": i % 2, "alone": i % 3 == 0, "delta": [1, 0]}


func _human_step(scene: Node) -> void:
	if scene.calling() and scene.turn == 0:
		scene.hint()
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
		scene.discard(scene.hint_card)
	elif scene.phase == "play" and scene.turn == 0:
		scene.play_human(R.legal(scene.hands[0], scene.trick, scene.trump)[0])


## Plays the current hand to its end (instant mode runs the computer seats).
func _finish_hand(scene: Node) -> void:
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 300:
		guard += 1
		if scene.turn == 0 and scene.phase in ["call1", "call2", "discard", "play"]:
			_human_step(scene)
		else:
			scene._pump()


func _sheet_texts(scene: Node) -> Array[String]:
	var out: Array[String] = []
	for node in scene.sheet_layer.find_children("*", "Label", true, false):
		out.append((node as Label).text)
	return out


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _new_scene(true)
	await _settle(4)
	scene.qa_reset(57)
	expect(scene.ledger.is_empty(), "a fresh game has an empty ledger")

	# Play until four hands are finished, then check the ledger against the scores.
	var guard := 0
	while scene.ledger.size() < 4 and scene.phase != "finished" and guard < 40:
		guard += 1
		_finish_hand(scene)
		if scene.phase == "hand_end" and scene.ledger.size() < 4:
			scene.next_hand()
	expect(scene.ledger.size() == scene.hand_no - 1, "one entry per finished hand (%d of %d)" % [scene.ledger.size(), scene.hand_no - 1])
	var sum := [0, 0]
	for i in scene.ledger.size():
		var e: Dictionary = scene.ledger[i]
		expect(e["hand"] == i + 1, "entry %d is hand %d" % [i, i + 1])
		expect(e["trump"] >= 0 and e["trump"] <= 3 and e["maker_team"] >= 0 and e["maker_team"] <= 1, "entry %d names a trump and a team" % i)
		sum[0] += int(e["delta"][0])
		sum[1] += int(e["delta"][1])
	expect(sum[0] == scene.scores[0] and sum[1] == scene.scores[1], "ledger points add up to the score (%s vs %s)" % [sum, scene.scores])

	# The menu lists the newest hand first, at most twelve lines.
	scene.sheets.open_menu()
	await _settle(2)
	var lines: Array[String] = []
	for t in _sheet_texts(scene):
		if t.begins_with("Hand "):
			lines.append(t)
	expect(lines.size() == mini(scene.ledger.size(), 12), "the menu lists the ledger (%d lines)" % lines.size())
	expect(lines.size() > 0 and lines[0] == scene.sheets.ledger_line(scene.ledger[scene.ledger.size() - 1]), "the menu lists the newest hand first")
	expect(_sheet_texts(scene).has("This game"), "the menu has a This game section")
	scene.sheets.close_sheets()

	# Persisted and reloaded in a fresh instance (no timers started during the check).
	scene.persist()
	var saved: Array = scene.ledger.duplicate(true)
	scene.queue_free()
	await _settle(1)
	var again := _new_scene(false)
	expect(again.ledger == saved, "a relaunch restores the same ledger")
	again.step_timer.stop()
	again.queue_free()
	await _settle(1)

	# Malformed ledger values load safely; only valid entries survive.
	var f := FileAccess.open(SAVE, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())["state"]
	f.close()
	var good := {"hand": 1, "trump": 2, "maker_team": 0, "alone": false, "delta": [1, 0]}
	var cases: Array = [
		["junk", []],
		[{"hand": 1}, []],
		[[{"hand": 1, "trump": 7, "maker_team": 0, "alone": false, "delta": [1, 0]}, 5, "x"], []],
		[[{"hand": 1, "trump": 2, "maker_team": 0, "alone": "yes", "delta": [1, 0]}], []],
		[[{"hand": 1, "trump": 2, "maker_team": 0, "alone": false, "delta": [1]}], []],
		[[{"hand": 1, "trump": 2, "maker_team": 0, "alone": false, "delta": [1, 0]}, {"hand": 2, "trump": 1, "maker_team": 1, "alone": true, "delta": [0, 9]}], [good]],
	]
	for c in cases:
		var state := data.duplicate(true)
		state["ledger"] = c[0]
		var fw := FileAccess.open(SAVE, FileAccess.WRITE)
		fw.store_string(JSON.stringify({"version": 1, "state": state}))
		fw.close()
		var bad := _new_scene(false)
		var want: Array = c[1]
		expect(bad.ledger == want, "malformed ledger %s loads as %s (got %s)" % [JSON.stringify(c[0]), JSON.stringify(want), JSON.stringify(bad.ledger)])
		bad.step_timer.stop()
		bad.queue_free()
		await _settle(1)

	# The cap holds at 40 on load and when a hand is added.
	var big: Array = []
	for i in range(1, 46):
		big.append(_entry(i))
	var over := data.duplicate(true)
	over["ledger"] = big
	var fo := FileAccess.open(SAVE, FileAccess.WRITE)
	fo.store_string(JSON.stringify({"version": 1, "state": over}))
	fo.close()
	var capped := _new_scene(false)
	expect(capped.ledger.size() == 40 and capped.ledger[0]["hand"] == 6 and capped.ledger[39]["hand"] == 45, "a saved ledger of 45 loads as the newest 40 (%d)" % capped.ledger.size())
	capped.step_timer.stop()
	capped.queue_free()
	await _settle(1)

	scene = _new_scene(true)
	await _settle(2)
	scene.qa_reset(58)
	var full: Array = []
	for i in range(1, 41):
		full.append(_entry(i))
	scene.ledger = full
	var hand_no: int = scene.hand_no
	_finish_hand(scene)
	expect(scene.ledger.size() == 40, "a finished hand keeps the ledger at 40 (%d)" % scene.ledger.size())
	expect(scene.ledger[0]["hand"] == 2 and scene.ledger[39]["hand"] == hand_no, "the oldest entry drops and the new hand is last")
	expect(scene.ledger[39]["delta"] == [int(scene.result["delta"][0]), int(scene.result["delta"][1])], "the new entry records the hand's points")

	# A new game clears the ledger, and the menu says so.
	scene.new_game()
	expect(scene.ledger.is_empty(), "a new game clears the ledger")
	scene.sheets.open_menu()
	await _settle(2)
	expect(_sheet_texts(scene).has("No hands yet."), "an empty ledger says No hands yet")
	scene.sheets.close_sheets()
	scene.queue_free()
	await _settle(1)
	_clean()
	print("ledger checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
