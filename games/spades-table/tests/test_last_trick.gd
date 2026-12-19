extends SceneTree
## "Last trick" peek on the real scene: the button stays disabled until a trick is
## collected, its sheet shows the four cards in play order with the winner lifted
## and closes back to the button, undo across a collect restores the earlier trick,
## a save keeps it, and an old or corrupt save still resumes the hand. The action
## row fits its key labels on a small phone (375 x 667) and a tall one (430 x 932).
const R = preload("res://scripts/rules.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const SAVE := "user://spades_v1.json"
const SEAT_NAMES := ["You", "West", "Partner", "East"]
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
		push_error("last trick watchdog")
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


func _read_save() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	return parsed["state"]


func _write_state(state: Dictionary) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()


## One human step by hand: a hinted bid, or the first legal card.
func _human_step(scene: Node) -> void:
	if scene.phase == "bid" and scene.turn == 0:
		scene.hint()
		scene.confirm_bid()
	elif scene.phase == "play" and scene.turn == 0:
		scene.play_human(R.legal(scene.hands[0], scene.trick, scene.broken)[0])


## Steps the hand without timers until a trick is complete (or the hand ends).
func _ready_trick(scene: Node) -> void:
	var guard := 0
	while not (scene.phase in ["trick", "hand_end", "finished"]) and guard < 80:
		guard += 1
		if scene.turn == 0 and scene.phase in ["bid", "play"]:
			_human_step(scene)
		else:
			scene._auto_step()
	scene.step_timer.stop()


## Collects the ready trick and reports what was cleared, who took it, and the last trick before it.
func _collect(scene: Node) -> Dictionary:
	var seats: Array = []
	for i in scene.trick.size():
		seats.append(R.seat_of(scene.leader, i))
	var pre := {"cards": scene.trick.duplicate(), "seats": seats,
		"tricks": scene.tricks.duplicate(), "prev": scene.last_trick.duplicate(true), "winner": -1}
	scene.collect()
	for s in 4:
		if int(scene.tricks[s]) == int(pre["tricks"][s]) + 1:
			pre["winner"] = s
	scene.step_timer.stop()
	return pre


func _sheet_labels(scene: Node) -> Array[String]:
	var out: Array[String] = []
	for node in scene.sheet_layer.find_children("*", "Label", true, false):
		out.append((node as Label).text)
	return out


func _sheet_button(scene: Node, text: String) -> Button:
	for node in scene.sheet_layer.find_children("*", "Button", true, false):
		if (node as Button).accessibility_name == text:
			return node as Button
	return null


## True when the key's label, with its padding, fits inside the key button.
func _key_fits(key: Button, text: String) -> bool:
	var needed: float = key.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var pad: float = key.get_theme_stylebox("normal").get_minimum_size().x
	return key.size.x - pad >= needed


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _new_scene(true)
	await _settle(4)
	scene.qa_reset(41)
	scene.instant = false
	scene.step_timer.stop()
	var btn: Button = scene.hud.last_btn

	# At the deal: no trick to show, the button is disabled and does nothing.
	expect(not scene.can_peek(), "no last trick right after the deal")
	expect(btn.disabled, "the Last trick button is disabled at the deal")
	expect(btn.accessibility_name == "Last trick", "the button is named Last trick")
	expect(btn.custom_minimum_size.x >= 44.0 and btn.custom_minimum_size.y >= 44.0, "the Last trick button is at least 44 pt")
	btn.pressed.emit()
	await _settle(1)
	expect(scene.sheet_layer.get_child_count() == 0, "a disabled Last trick opens no sheet")

	# Play to the first collected trick and check exactly what was cleared.
	_ready_trick(scene)
	expect(scene.phase == "trick", "a trick is complete to collect")
	var pre := _collect(scene)
	var lt: Dictionary = scene.last_trick
	expect(pre["winner"] >= 0, "one seat took the trick")
	expect(lt["cards"] == pre["cards"] and lt["seats"] == pre["seats"], "last trick holds the exact cards and seats played")
	expect(lt["winner"] == pre["winner"], "last trick names the seat whose trick count rose")
	expect(lt["cards"].size() == 4 and lt["seats"].size() == 4, "last trick has four cards and four seats")
	expect(scene.can_peek() and not btn.disabled, "the button is enabled after a collect")

	# The action row must fit its key labels at 375 x 667 and at 430 x 932.
	for size in [Vector2i(375, 667), Vector2i(430, 932)]:
		root.size = size
		await _settle(6)
		var key: Button = scene.hud.key_btn
		expect(key.is_visible_in_tree(), "the main key is shown at %s" % str(size))
		for label in ["Pick a bid", "Next hand", "New game"]:
			expect(_key_fits(key, label), "%s fits the key at %s (key %d)" % [label, str(size), int(key.size.x)])
	root.size = Vector2i(414, 896)
	await _settle(4)

	# The button opens a sheet with the cards in play order, the winner lifted and a Won by line.
	btn.pressed.emit()
	await _settle(2)
	var labels := _sheet_labels(scene)
	var who: String = "you" if lt["winner"] == 0 else str(scene.seat_name(lt["winner"]))
	expect(labels.has("Won by %s" % who), "the sheet says Won by %s (%s)" % [who, labels])
	var seat_order: Array[String] = []
	for l in labels:
		if l in SEAT_NAMES:
			seat_order.append(l)
	var want_order: Array[String] = []
	for s in lt["seats"]:
		want_order.append(scene.seat_name(s))
	expect(seat_order == want_order, "seat labels run in play order (%s)" % [seat_order])
	var faces := 0
	var lifted := 0
	for node in scene.sheet_layer.find_children("*", "Control", true, false):
		if node is CardFace:
			faces += 1
			if (node as CardFace).lifted:
				lifted += 1
	expect(faces == 4, "the sheet shows four cards (%d)" % faces)
	expect(lifted == 1, "exactly the winning card is lifted (%d)" % lifted)
	var close := _sheet_button(scene, "Close")
	expect(close != null, "the sheet has a Close button")
	close.pressed.emit()
	await _settle(3)
	expect(scene.sheet_layer.get_child_count() == 0, "Close removes the sheet")
	expect(root.gui_get_focus_owner() == btn, "Close returns focus to Last trick")

	# Undo across a collect: find a trick where the human acted before it was collected.
	var crossing := false
	var tries := 0
	while not crossing and tries < 6 and not (scene.phase in ["hand_end", "finished"]):
		tries += 1
		var stack_before: int = scene.undo_stack.size()
		_ready_trick(scene)
		if scene.phase != "trick":
			break
		var pre2 := _collect(scene)
		if scene.undo_stack.size() > stack_before:
			crossing = true
			var snap: Dictionary = scene.undo_stack.back()
			expect(snap["last_trick"] == pre2["prev"], "the undo snapshot keeps the last trick from before the human's card")
			scene.undo()
			expect(scene.last_trick == pre2["prev"], "undo across a collect restores the previous last trick")
			expect(scene.phase == "play", "undo leaves the hand in play")
	expect(crossing, "found a trick where undo crosses a collect")

	# A saved hand keeps its last trick across a relaunch.
	_ready_trick(scene)
	_collect(scene)
	var kept: Dictionary = scene.last_trick.duplicate(true)
	expect(not kept.is_empty(), "a trick is kept before saving")
	var hand_before: Array = scene.hands[0].duplicate()
	scene.persist()
	scene.queue_free()
	await _settle(1)
	var again := _new_scene(false)
	expect(again.last_trick == kept, "a relaunch restores the same last trick")
	expect(again.hands[0] == hand_before, "a relaunch restores the same hand")
	again.step_timer.stop()
	again.queue_free()
	await _settle(1)

	# Old saves without the key still resume the hand; malformed values load as no trick.
	scene = _new_scene(true)
	await _settle(2)
	scene.instant = false
	scene.qa_reset(43)
	scene.instant = false
	scene.step_timer.stop()
	_ready_trick(scene)
	_collect(scene)
	scene.persist()
	var saved_phase: String = scene.phase
	var saved_hand: Array = scene.hands[0].duplicate()
	scene.queue_free()
	await _settle(1)
	var base := _read_save()
	var legacy := base.duplicate(true)
	legacy["hand"].erase("last_trick")
	_write_state(legacy)
	var old := _new_scene(false)
	expect(old.phase == saved_phase and old.hands[0] == saved_hand, "a save without last_trick still resumes the hand")
	expect(old.last_trick.is_empty() and not old.can_peek(), "a save without last_trick has no last trick")
	old.step_timer.stop()
	old.queue_free()
	await _settle(1)
	var bad_values: Array = [
		{"cards": [1, 2, 3, 4], "seats": [0, 1, 2, 3], "winner": 9},
		{"cards": [99, 2, 3, 4], "seats": [0, 1, 2, 3], "winner": 0},
		{"cards": [1, 2, 3], "seats": [0, 1, 2], "winner": 0},
		{"cards": [1, 2, 3, 4], "seats": [0, 1, 2, 2], "winner": 0},
		{"cards": [1, 2, 3, 4], "seats": [0, 1, 2, 3], "winner": 0.5},
		{"cards": [1, 2, 3, 4, 5], "seats": [0, 1, 2, 3, 0], "winner": 0},
		"junk",
	]
	for bad in bad_values:
		var state := base.duplicate(true)
		state["hand"]["last_trick"] = bad
		_write_state(state)
		var corrupt := _new_scene(false)
		expect(corrupt.last_trick.is_empty(), "corrupt last trick %s loads as none" % str(bad))
		expect(corrupt.phase == saved_phase and corrupt.hands[0] == saved_hand, "corrupt last trick %s keeps the hand" % str(bad))
		corrupt.step_timer.stop()
		corrupt.queue_free()
		await _settle(1)

	_clean()
	print("last trick checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
