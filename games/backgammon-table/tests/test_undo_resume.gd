extends SceneTree
## G4 and G7 (docs/game-qa-master-checklist.md): undo stress and chains through the real tap
## path, rapid and busy input, resume from a mid-turn save, and old or damaged save files.
const R = preload("res://scripts/rules.gd")
const MAIN := "res://scenes/main.tscn"
const SAVE := "user://backgammon_v1.json"
var checks := 0
var failures := 0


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
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _write(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	return scene


## A clean save, a new table, and the computer's moves kept out of the way of tests that
## pick their own moves.
func _start() -> Node:
	_clean()
	var scene := _fresh()
	scene.auto_move = false
	return scene


## The full table state: the game, the die chosen, the bar and the dice left.
func _snap(scene: Node) -> String:
	var now: Dictionary = scene.st
	var bar: int = int((now["b"][0] as Array)[R.BAR])
	return "%s|die=%d|bar=%d|left=%s" % [JSON.stringify(now), int(scene.die_sel), bar, JSON.stringify(now["left"])]


func _sides_ok(scene: Node) -> bool:
	var now: Dictionary = scene.st
	if not R.valid(now):
		return false
	for side in 2:
		var total := 0
		for v in now["b"][side]:
			total += int(v)
		if total != R.CHECKERS:
			return false
	return true


func _random_step(scene: Node, rng: RandomNumberGenerator) -> Dictionary:
	var legal: Array = scene.legal_cache
	return legal[rng.randi() % legal.size()]


## One move through the real taps: a die first when asked, then the checker, then the point.
func _play_ui(scene: Node, s: Dictionary, by_die: bool) -> void:
	if by_die:
		var idx: int = (scene.st["left"] as Array).find(s["die"])
		scene.tap_die(idx)
	scene.tap_point(int(s["from"]))
	scene.tap_point(int(s["to"]))


# ── G4: undo stress ─────────────────────────────────────────────────────────
func _stress_single() -> void:
	var scene := _start()
	await _settle(3)
	var undone := 0
	var committed := 0
	var skipped := 0
	for seed_no in range(1, 1001):
		scene.qa_reset(seed_no)
		if not scene.my_turn() or (scene.legal_cache as Array).is_empty():
			skipped += 1
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_no, 17])
		var before := _snap(scene)
		var s := _random_step(scene, rng)
		_play_ui(scene, s, rng.randf() < 0.5)
		expect(_snap(scene) != before, "seed %d: the tapped move changed the table" % seed_no)
		expect(_sides_ok(scene), "seed %d: 15 checkers a side after the move" % seed_no)
		if scene.can_undo():
			scene.undo()
			undone += 1
			expect(_snap(scene) == before, "seed %d: undo restores the full state" % seed_no)
			expect(not scene.can_undo() and (scene.undo_stack as Array).is_empty(), "seed %d: empty stack, no undo" % seed_no)
		else:
			# The move ended the turn: the turn is committed and no undo may be offered.
			committed += 1
			expect((scene.undo_stack as Array).is_empty() and not scene.can_undo(), "seed %d: committed turn offers no undo" % seed_no)
		expect(bool(scene.undo_btn.disabled) == (not scene.can_undo()), "seed %d: Undo button matches can_undo()" % seed_no)
		if seed_no % 10 == 0:
			await process_frame
	expect(skipped <= 5, "single undo: almost every seed starts on your turn (%d skipped)" % skipped)
	expect(undone >= 800, "single undo: most moves were undone (%d undone, %d committed)" % [undone, committed])
	print("single undo: %d undone, %d committed, %d skipped" % [undone, committed, skipped])
	scene.queue_free()
	await _settle(2)


## A turn with two dice ends on its second move, which commits it. Chains of several
## moves can only be undone on doubles (four moves), so this test takes doubles rolls
## and asks for 2-4 moves; a chain that reaches the end of the turn must be committed.
func _stress_chains() -> void:
	var scene := _start()
	await _settle(3)
	var full := 0
	var committed := 0
	var plain_commits := 0
	var seed_no := 1000
	while full < 120 and seed_no < 6000:
		seed_no += 1
		scene.qa_reset(seed_no)
		if not scene.my_turn() or (scene.legal_cache as Array).is_empty():
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_no, 29])
		var dice_now: int = (scene.st["left"] as Array).size()
		if dice_now == 2:
			# A two-dice turn: the second move ends it, so the stack must clear.
			_play_ui(scene, _random_step(scene, rng), false)
			if scene.my_turn() and not (scene.legal_cache as Array).is_empty():
				_play_ui(scene, _random_step(scene, rng), false)
			expect((scene.undo_stack as Array).is_empty() and not scene.can_undo(), "seed %d: a two-dice turn commits on its second move" % seed_no)
			plain_commits += 1
			continue
		var k: int = 2 + rng.randi() % 3
		var start_rolls: int = int(scene.st["rolls"])
		var snaps: Array = []
		var turn_alive := true
		for j in k:
			if not scene.my_turn() or (scene.legal_cache as Array).is_empty():
				turn_alive = false
				break
			snaps.append(_snap(scene))
			_play_ui(scene, _random_step(scene, rng), rng.randf() < 0.5)
			expect(_sides_ok(scene), "chain %d: 15 checkers a side" % seed_no)
			if int(scene.st["rolls"]) != start_rolls or not scene.my_turn():
				turn_alive = false
				break
		if not turn_alive:
			committed += 1
			expect((scene.undo_stack as Array).is_empty() and not scene.can_undo(), "chain %d: committed turn offers no undo" % seed_no)
			continue
		full += 1
		expect((scene.undo_stack as Array).size() == snaps.size(), "chain %d: one undo entry per move" % seed_no)
		for j in range(snaps.size() - 1, -1, -1):
			expect(scene.can_undo(), "chain %d: undo offered before move %d" % [seed_no, j + 1])
			scene.undo()
			expect(_snap(scene) == snaps[j], "chain %d: undo %d returns to the state before move %d" % [seed_no, snaps.size() - j, j + 1])
		expect(not scene.can_undo() and (scene.undo_stack as Array).is_empty(), "chain %d: stack empty after all undos" % seed_no)
		if seed_no % 10 == 0:
			await process_frame
	expect(full >= 100, "chains: enough doubles chains were undone back to the roll (%d)" % full)
	print("chains: %d doubles chains undone back to the roll, %d ended by commit, %d two-dice turns committed" % [full, committed, plain_commits])
	scene.queue_free()
	await _settle(2)


# ── G4: rapid and busy input ────────────────────────────────────────────────
func _rapid_busy() -> void:
	var scene := _start()
	await _settle(3)
	var checked := 0
	for seed_no in range(2001, 2041):
		scene.qa_reset(seed_no)
		if not scene.my_turn() or (scene.legal_cache as Array).is_empty():
			continue
		checked += 1
		var s: Dictionary = (scene.legal_cache as Array)[0]
		var rolls0: int = int(scene.st["rolls"])
		var stack0: int = (scene.undo_stack as Array).size()
		var left0: int = (scene.st["left"] as Array).size()
		var to_p := int(s["to"])
		scene.tap_point(int(s["from"]))
		scene.tap_point(to_p)
		expect((scene.undo_stack as Array).size() == stack0 + 1 or int(scene.st["rolls"]) != rolls0,
			"seed %d: one accepted move is one undo entry" % seed_no)
		expect(_sides_ok(scene), "seed %d: 15 checkers a side after a tap pair" % seed_no)
		if int(scene.st["rolls"]) != rolls0:
			continue
		expect((scene.st["left"] as Array).size() == left0 - 1, "seed %d: the move used exactly one die" % seed_no)
		# A second tap on the same point must not play a second move.
		var snap1 := _snap(scene)
		scene.tap_point(to_p)
		expect(_snap(scene) == snap1 and (scene.undo_stack as Array).size() == stack0 + 1,
			"seed %d: a second tap on the same point moves nothing" % seed_no)
		# While the computer is moving (busy), taps and undo are refused.
		var sel_before: int = int(scene.sel_from)
		scene.busy = true
		var legal2: Array = scene.legal_cache
		if not legal2.is_empty():
			scene.tap_point(int(legal2[0]["from"]))
			scene.tap_point(int(legal2[0]["to"]))
		scene.undo()
		expect(_snap(scene) == snap1 and int(scene.sel_from) == sel_before and (scene.undo_stack as Array).size() == stack0 + 1,
			"seed %d: taps and undo while busy change nothing" % seed_no)
		scene.busy = false
		scene.undo()
		expect((scene.undo_stack as Array).size() == stack0 and _sides_ok(scene), "seed %d: one undo removes one move" % seed_no)
	expect(checked >= 30, "rapid: enough seeds with a move (%d)" % checked)
	print("rapid and busy: %d tables checked" % checked)
	scene.queue_free()
	await _settle(2)


# ── G7: resume mid-turn ─────────────────────────────────────────────────────
func _resume() -> void:
	var scene := _start()
	await _settle(4)
	var found := false
	for seed_no in range(3001, 3100):
		scene.qa_reset(seed_no)
		if not scene.my_turn() or (scene.legal_cache as Array).is_empty():
			continue
		_play_ui(scene, (scene.legal_cache as Array)[0], false)
		if scene.can_undo():
			found = true
			break
	expect(found, "resume: found a turn that is still open after one move")
	if not found:
		scene.queue_free()
		await _settle(2)
		return
	var start_state := JSON.stringify((scene.undo_stack as Array)[0])
	scene.persist()
	var saved_now := JSON.stringify(scene.st)
	var saved_stack := JSON.stringify(scene.undo_stack)
	var stack_n: int = (scene.undo_stack as Array).size()
	scene.queue_free()
	await _settle(3)
	var again := _fresh()
	await _settle(4)
	expect(JSON.stringify(again.st) == saved_now, "resume: the game is exactly the saved one")
	expect((again.undo_stack as Array).size() == stack_n and JSON.stringify(again.undo_stack) == saved_stack,
		"resume: undo history size and content match the save")
	expect(again.can_undo(), "resume: undo works after a restart")
	var before_undo := _snap(again)
	again.undo()
	expect(JSON.stringify(again.st) == start_state and (again.undo_stack as Array).is_empty(),
		"resume: undo after a restart returns to the start of the turn")
	expect(_snap(again) != before_undo, "resume: the undo changed the table")
	again.queue_free()
	await _settle(2)


# ── G7: old and damaged saves ───────────────────────────────────────────────
func _old_save() -> void:
	_clean()
	var game: Dictionary = R.new_game(3)
	_write(JSON.stringify({"version": 1, "state": {"game_no": 3, "scores": [1, 2], "level": 1,
		"game": {"state": game, "undo": []}}}))
	var scene := _fresh()
	await _settle(4)
	expect(not (scene.st as Dictionary).is_empty() and R.valid(scene.st), "old save: loads without error")
	expect(scene.game_no == 3, "old save: the game number is kept")
	expect(scene.scores == [1, 2], "old save: scores are kept")
	expect(scene.auto_move == true, "old save: auto_move defaults to on")
	expect(scene.gammon_double == false, "old save: gammon_double defaults to off")
	expect(scene.reduced_motion == false and scene.games_played == 0 and scene.games_won == 0,
		"old save: other missing options take their defaults")
	scene.queue_free()
	await _settle(2)


func _bad_saves() -> void:
	var cases := {
		"unparsable text": "{\"version\":1,\"state\":{ broken",
		"a JSON array": "[1,2,3]",
		"oversized file": "x".repeat(500000),
		"valid wrapper, bad game": "{\"version\":1,\"state\":{\"game_no\":5,\"game\":{\"state\":{\"b\":\"x\"}}}}",
	}
	for label in cases:
		_write(cases[label])
		var scene := _fresh()
		await _settle(4)
		var want := 5 if label == "valid wrapper, bad game" else 1
		expect(R.valid(scene.st), "%s: starts a valid game" % label)
		expect(scene.game_no == want and int(scene.st["number"]) == want, "%s: starts a fresh game %d" % [label, want])
		expect((scene.undo_stack as Array).is_empty(), "%s: no undo history" % label)
		scene.queue_free()
		await _settle(2)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	await _stress_single()
	await _stress_chains()
	await _rapid_busy()
	await _resume()
	await _old_save()
	await _bad_saves()
	_clean()
	print("test_undo_resume: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
