extends SceneTree
## Undo and persistence under longer random play: pure rules histories that never mutate
## an earlier state, 60 scene moves walked back to the start, a save and reload mid-deal
## with up to 40 undo steps, and an old-format or damaged save that must still load.
const R = preload("res://scripts/rules.gd")
const SAVE_PATH := "user://freecell_v1.json"
var checks := 0
var failures := 0
var had_backup := false
var backup := PackedByteArray()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(250.0)
	watchdog.timeout.connect(func() -> void:
		push_error("undo stress watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _remove_save() -> void:
	for p in [SAVE_PATH, SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _backup_save() -> void:
	had_backup = FileAccess.file_exists(SAVE_PATH)
	if had_backup:
		backup = FileAccess.get_file_as_bytes(SAVE_PATH)
	_remove_save()


func _restore_save() -> void:
	_remove_save()
	if had_backup:
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_buffer(backup)
			f.close()


func _write_text(text: String) -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _open_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)
	return scene


func _pick(rng: RandomNumberGenerator, st: Dictionary) -> Dictionary:
	var moves: Array = R.legal_moves(st)
	if moves.is_empty():
		return {}
	return moves[rng.randi() % moves.size()]


## Plays up to count random legal moves through the player path, recording the key and
## move count after each. Stops early on a win or a stuck table.
func _play(scene: Node, rng: RandomNumberGenerator, count: int, keys: Array, counts: Array) -> void:
	for _k in count:
		if scene.done:
			break
		var m: Dictionary = _pick(rng, scene.st)
		if m.is_empty():
			break
		scene.sel = {"from": m["from"], "i": m["i"], "n": m["n"]}
		var before: int = scene.moves
		scene._try(m, -1)
		expect(scene.moves == before + 1, "a random legal move is made by the player path")
		keys.append(R.key(scene.st))
		counts.append(scene.moves)


func _pure_histories() -> void:
	var played := 0
	for d in range(1, 21):
		var rng := RandomNumberGenerator.new()
		rng.seed = 9000 + d
		var st: Dictionary = R.deal(d)
		var states: Array = [R.copy(st)]
		var keys: Array = [R.key(st)]
		for _step in 80:
			var m: Dictionary = _pick(rng, st)
			if m.is_empty():
				break
			expect(R.can_move(st, m), "deal %d: a listed move is legal" % d)
			var before := R.key(st)
			var nx: Dictionary = R.apply(st, m)
			expect(R.key(st) == before, "deal %d: apply leaves its input unchanged" % d)
			st = nx
			states.append(R.copy(st))
			keys.append(R.key(st))
			played += 1
		# Walk the recorded copies back: each must still be a valid deal with its own key.
		for i in states.size():
			var idx: int = states.size() - 1 - i
			expect(R.valid(states[idx]), "deal %d: recorded state %d is a valid deal" % [d, idx])
			expect(R.key(states[idx]) == keys[idx], "deal %d: recorded state %d was not mutated later" % [d, idx])
	expect(played > 0, "the pure random play made moves")
	print("pure histories: 20 deals, %d moves" % played)


func _scene_part() -> void:
	_backup_save()
	var scene: Node = await _open_scene()
	scene.new_deal(7)
	await _settle(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7070

	# 60 random moves, then undo back through the whole recorded history.
	var keys: Array = [R.key(scene.st)]
	var counts: Array = [scene.moves]
	var start_key: String = keys[0]
	_play(scene, rng, 60, keys, counts)
	var n: int = keys.size() - 1
	expect(n >= 20, "a random game made at least 20 moves (%d)" % n)
	var step := 0
	while scene.can_undo() and step < 120 and step < n:
		scene.undo()
		step += 1
		expect(R.key(scene.st) == keys[n - step], "undo step %d restores the earlier position" % step)
		expect(scene.moves == counts[n - step], "undo step %d restores the earlier move count" % step)
	expect(step == n, "undo walks back every recorded move (%d of %d)" % [step, n])
	expect(R.key(scene.st) == start_key and scene.moves == 0, "undo ends on the starting position")
	expect(not scene.can_undo(), "nothing is left to undo at the start")

	# Save mid-game, free the scene, and resume with up to 40 undo steps.
	keys = [R.key(scene.st)]
	counts = [scene.moves]
	_play(scene, rng, 30, keys, counts)
	var n2: int = keys.size() - 1
	scene.persist()
	var mid_key: String = R.key(scene.st)
	var mid_moves: int = scene.moves
	scene.queue_free()
	await _settle(2)
	scene = await _open_scene()
	expect(scene.deal_no == 7, "the reloaded game keeps its deal number")
	expect(scene.moves == mid_moves, "the reloaded game keeps its move count")
	expect(R.key(scene.st) == mid_key and R.valid(scene.st), "the reloaded game keeps its position")
	step = 0
	while scene.can_undo() and step < 40 and step < n2:
		scene.undo()
		step += 1
		expect(R.key(scene.st) == keys[n2 - step], "undo step %d after reload restores the earlier position" % step)
		expect(scene.moves == counts[n2 - step], "undo step %d after reload restores the move count" % step)
	expect(step == mini(40, n2), "undo after reload covers the saved history (%d steps)" % step)
	scene.queue_free()
	await _settle(2)

	# An old-format save (no "game" key) loads its deal and stats.
	_write_text('{"version":1,"state":{"deal_no":3,"games_played":2,"games_won":1}}')
	scene = await _open_scene()
	expect(scene.deal_no == 3, "an old save without a game loads deal 3")
	expect(scene.games_won == 1 and scene.games_played == 2, "an old save keeps games_won 1 and games_played 2")
	expect(R.valid(scene.st) and not R.legal_moves(scene.st).is_empty(), "an old save gives a playable deal")
	scene.queue_free()
	await _settle(2)

	# A corrupt save must not crash; it starts a playable deal 1.
	_write_text("{not json")
	scene = await _open_scene()
	expect(scene.deal_no == 1, "a corrupt save starts deal 1")
	expect(R.valid(scene.st) and not R.legal_moves(scene.st).is_empty(), "a corrupt save gives a playable deal")
	scene.queue_free()
	await _settle(2)
	_restore_save()


func _run() -> void:
	root.size = Vector2i(414, 896)
	_pure_histories()
	await _scene_part()
	print("test_undo_stress: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
