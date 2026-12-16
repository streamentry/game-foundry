extends SceneTree
## Undo stress: seeded random play through the real scene's own methods, in both modes, rounds
## 1..40. Every undo must return to the exact state recorded before the move it takes back, undo
## never crosses a finished round, and a save reloads with the same undo chain.
const R = preload("res://scripts/rules.gd")
const SEED := 20261216
const MIN_ACTIONS := 1000
const ROUND_CAP := 400
const UNDO_LIMIT := 60
var checks := 0
var failures := 0
var actions := 0
var undos := 0
var saves := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(400.0)
	watchdog.timeout.connect(func() -> void:
		push_error("undo stress watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://dominoes_v1.json", "user://dominoes_v1.json.tmp"]:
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
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var scene := _fresh()
	await _settle(5)
	for m in ["draw", "block"]:
		scene.mode = m
		for r in range(1, 41):
			scene.qa_reset(r)
			_round(scene, rng, m, r)
	expect(actions >= MIN_ACTIONS, "at least %d random actions (%d)" % [MIN_ACTIONS, actions])
	print("test_undo_stress: %d actions, %d undos, %d saves, %d checks, %d failures" % [actions, undos, saves, checks, failures])
	scene.queue_free()
	await _settle(2)
	_clean()
	quit(1 if failures > 0 else 0)


## Plays one round to its end (or the cap) with random legal choices. `hist` mirrors the undo
## chain: the key of the state an undo can return to, oldest first.
func _round(scene: Node, rng: RandomNumberGenerator, mode: String, n: int) -> void:
	var hist: Array = []
	var steps := 0
	while scene.st["phase"] != "over" and steps < ROUND_CAP:
		steps += 1
		if not scene.my_turn():
			expect(false, "%s round %d: it is your turn again after the computer replied" % [mode, n])
			return
		expect(scene.undo_stack.size() == hist.size(), "%s round %d: undo chain has %d entries, expected %d" % [mode, n, scene.undo_stack.size(), hist.size()])
		if not hist.is_empty():
			expect(R.key(scene.undo_stack.back()) == hist.back(), "%s round %d: newest undo entry matches the recorded state" % [mode, n])
		if steps % 7 == 0:
			_check_save(scene, hist, mode, n)
		var choices: Array = []
		if not R.legal_plays(scene.st, 0).is_empty():
			choices.append("play")
		if scene.can_draw_now():
			choices.append("draw")
		if scene.can_pass_now():
			choices.append("pass")
		var can_back: bool = scene.can_undo()
		if choices.is_empty() and not can_back:
			expect(false, "%s round %d: no action is open on your turn" % [mode, n])
			return
		# Undo is taken about one time in five, so rounds still move forward to their end.
		var pick: String
		if can_back and (choices.is_empty() or rng.randf() < 0.2):
			pick = "undo"
		else:
			pick = choices[rng.randi() % choices.size()]
		var pre_key := R.key(scene.st)
		actions += 1
		match pick:
			"play":
				var plays: Array = R.legal_plays(scene.st, 0)
				var p: Dictionary = plays[rng.randi() % plays.size()]
				scene.tap_tile(p["tile"])
				if scene.sel >= 0:
					scene.tap_end(p["end"])
			"draw":
				scene.tap_boneyard()
			"pass":
				scene.pass_turn()
			"undo":
				undos += 1
				var want: String = hist.pop_back()
				scene.undo()
				expect(R.key(scene.st) == want, "%s round %d step %d: undo restores the exact state before the last move" % [mode, n, steps])
				expect(scene.st["turn"] == 0 and scene.st["phase"] == "play", "%s round %d step %d: undo leaves you to move" % [mode, n, steps])
				continue
		if scene.st["phase"] == "over":
			hist.clear()
		elif R.key(scene.st) != pre_key:
			hist.append(pre_key)
			if hist.size() > UNDO_LIMIT:
				hist.pop_front()
	if scene.st["phase"] == "over":
		expect(not scene.can_undo(), "%s round %d: nothing to undo once the round is over" % [mode, n])
		expect(scene.undo_stack.is_empty(), "%s round %d: the undo chain is cleared when the round ends" % [mode, n])
		_check_save(scene, hist, mode, n)
	else:
		expect(false, "%s round %d: round did not finish within %d steps" % [mode, n, ROUND_CAP])


## Saves, reloads through the save file's own restore path, and checks the state and undo chain.
func _check_save(scene: Node, hist: Array, mode: String, n: int) -> void:
	saves += 1
	var key_before := R.key(scene.st)
	var can_before: bool = scene.can_undo()
	scene.persist()
	var data: Dictionary = scene.read_data()
	expect(data.has("game"), "%s round %d: the save holds the game" % [mode, n])
	if not data.has("game"):
		return
	scene._restore(data["game"])
	expect(R.key(scene.st) == key_before, "%s round %d: a reload restores the same state" % [mode, n])
	expect(scene.undo_stack.size() == hist.size(), "%s round %d: a reload keeps %d undo entries" % [mode, n, hist.size()])
	var same_chain: bool = scene.undo_stack.size() == hist.size()
	for i in mini(hist.size(), scene.undo_stack.size()):
		same_chain = same_chain and R.key(scene.undo_stack[i]) == hist[i]
	expect(same_chain, "%s round %d: a reload keeps the undo chain in order" % [mode, n])
	expect(scene.can_undo() == can_before, "%s round %d: can_undo matches after a reload" % [mode, n])
