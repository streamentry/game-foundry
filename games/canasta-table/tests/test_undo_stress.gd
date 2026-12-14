extends SceneTree
## Undo under stress: seeded hands and about 1000 random player actions through the real
## scene (draw, take the pile, lift, meld, group taps, discard, undo). After every undo the
## whole state must equal the state recorded before the action it takes back. A discard
## must leave nothing to undo.
const R = preload("res://scripts/rules.gd")
const ACTIONS := 1000
const PER_HAND := 120
const SAVE := "user://canasta_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(110.0)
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


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


## Sorted-key JSON, so two equal states always give the same text.
static func canon(v: Variant) -> String:
	return JSON.stringify(_sorted(v))


static func _sorted(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		var keys: Array = v.keys()
		keys.sort()
		for k in keys:
			out[k] = _sorted(v[k])
		return out
	if v is Array:
		var arr: Array = []
		for x in v:
			arr.append(_sorted(x))
		return arr
	return v


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = _fresh()
	await _settle(5)
	var rng := RandomNumberGenerator.new()
	var done := 0
	var undos := 0
	var discards := 0
	var hands := 0
	var seed_no := 0
	while done < ACTIONS:
		await _settle(1)
		seed_no += 7
		hands += 1
		scene.qa_reset(seed_no)
		rng.seed = seed_no * 7919 + 13
		# State keys recorded before each action that is still undoable, oldest first.
		var shadow: Array = []
		var per := 0
		while per < PER_HAND and done < ACTIONS and scene.st["phase"] != "over":
			per += 1
			done += 1
			var pre: String = canon(scene.st)
			var depth: int = scene.undo_stack.size()
			var hand_before: int = (scene.st["hands"][0] as Array).size()
			var was_play: bool = scene.st["phase"] == "play"
			var kind: int = rng.randi_range(0, 11)
			var is_undo := false
			if kind <= 1:
				scene.tap_stock()
			elif kind == 2:
				scene.tap_discard()
			elif kind <= 5:
				var hand: Array = scene.st["hands"][0]
				if not hand.is_empty():
					scene.tap_card(hand[rng.randi_range(0, hand.size() - 1)])
			elif kind == 6:
				scene.meld()
			elif kind == 7:
				var mine: Array = scene.st["melds"][0]
				if not mine.is_empty():
					scene.tap_meld(int(mine[rng.randi_range(0, mine.size() - 1)]["rank"]))
			elif kind == 8:
				scene._on_key()
			else:
				is_undo = true
				scene.undo()
			var post: String = canon(scene.st)
			var where := "seed %d, action %d" % [seed_no, done]
			expect(R.valid(scene.st), "the table stays valid (%s)" % where)
			if is_undo and depth > 0 and not shadow.is_empty():
				undos += 1
				var want: String = shadow.pop_back()
				expect(post == want, "undo restores the state recorded before the undone action (%s)" % where)
				expect(scene.undo_stack.size() == depth - 1, "undo takes one step off the stack (%s)" % where)
			elif is_undo:
				expect(post == pre, "undo with nothing to take back changes nothing (%s)" % where)
			elif scene.undo_stack.size() == depth + 1:
				shadow.append(pre)
			elif scene.undo_stack.is_empty():
				shadow.clear()
			var hand_after: int = (scene.st["hands"][0] as Array).size()
			if not is_undo and was_play and scene.undo_stack.is_empty() and hand_after == hand_before - 1:
				discards += 1
				expect(not scene.can_undo(), "no undo once you have discarded (%s)" % where)
				expect(scene.undo_stack.is_empty(), "the undo stack is empty after a discard (%s)" % where)
				var after_discard: String = canon(scene.st)
				scene.undo()
				expect(canon(scene.st) == after_discard, "undo after a discard does nothing (%s)" % where)
				shadow.clear()
			expect(shadow.size() == scene.undo_stack.size(), "the recorded history matches the undo stack (%s)" % where)
	expect(undos >= 50, "enough undos were exercised (%d)" % undos)
	expect(discards >= 10, "enough discards were exercised (%d)" % discards)
	expect(done == ACTIONS, "all %d actions ran (%d)" % [ACTIONS, done])
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_undo_stress: %d checks, %d failures (%d actions, %d hands, %d undos, %d discards)" % [checks, failures, done, hands, undos, discards])
	quit(1 if failures > 0 else 0)
