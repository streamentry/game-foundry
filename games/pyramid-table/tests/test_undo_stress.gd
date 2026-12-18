extends SceneTree
## Undo and saving under random play: seeded random legal moves on deals 1 to 20 with an undo
## every fifth action, a 60-move run undone back to its start, a save that comes back as it
## was, and a damaged save that starts a fresh deal.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(280.0)
	watchdog.timeout.connect(func() -> void:
		push_error("undo stress watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://pyramid_v1.json", "user://pyramid_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


## A fresh scene in the tree, with the same window size as the game's reference phone.
func _fresh() -> Node:
	root.size = Vector2i(414, 896)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	await _settle(5)
	return s


## One random legal move on the scene, or false when none is left.
func _random_move(scene: Node) -> bool:
	var legal: Array = R.legal_moves(scene.st)
	if legal.is_empty():
		return false
	scene._try(legal[rng.randi_range(0, legal.size() - 1)], -1)
	return true


func _run() -> void:
	_clean()
	rng.seed = 7
	var scene: Node = await _fresh()

	# Random play with an undo every fifth action, on deals 1 to 20.
	for n in range(1, 21):
		scene.new_deal(n)
		var hist: Array = []
		var actions := 0
		while actions < 60 and not scene.done:
			actions += 1
			if actions % 5 == 0 and not hist.is_empty():
				var before: Dictionary = hist.pop_back()
				scene.undo()
				expect(R.key(scene.st) == before["key"], "deal %d: undo restores the state before the last move" % n)
				expect(scene.moves == before["moves"], "deal %d: undo restores the move count" % n)
				continue
			var legal: Array = R.legal_moves(scene.st)
			if legal.is_empty():
				break
			var m: Dictionary = legal[rng.randi_range(0, legal.size() - 1)]
			hist.append({"key": R.key(scene.st), "moves": scene.moves})
			scene._try(m, -1)

	# Sixty moves forward on deal 1, then undo all of them back to the start.
	scene.new_deal(1)
	var start_key := R.key(scene.st)
	var applied := 0
	while applied < 60 and not scene.done:
		if not _random_move(scene):
			break
		applied += 1
	expect(scene.moves == applied, "the move count matches the moves played")
	var undos := 0
	while scene.can_undo():
		scene.undo()
		undos += 1
	expect(undos == applied, "every move can be undone")
	expect(R.key(scene.st) == start_key and scene.moves == 0, "undoing everything returns to the exact start")
	scene.queue_free()
	await _settle(2)

	# Save and resume mid-deal.
	scene = await _fresh()
	scene.new_deal(2)
	for k in 10:
		_random_move(scene)
	var key_saved := R.key(scene.st)
	var moves_saved: int = scene.moves
	scene.persist()
	scene.queue_free()
	await _settle(2)
	var again: Node = await _fresh()
	expect(R.key(again.st) == key_saved and again.moves == moves_saved and again.deal_no == 2, "a saved deal comes back as it was")
	expect(again.undo_stack.size() <= 40 and again.undo_stack.size() > 0, "the saved undo history is kept and capped at 40")
	again.queue_free()
	await _settle(2)

	# A corrupt save starts a fresh, valid deal.
	var f := FileAccess.open("user://pyramid_v1.json", FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	var third: Node = await _fresh()
	expect(R.valid(third.st) and R.pyramid_left(third.st) == 28, "a corrupt save starts a fresh valid deal")
	expect(third.moves == 0 and third.undo_stack.is_empty(), "a corrupt save gives a fresh history")
	third.queue_free()
	await _settle(2)
	_clean()
	print("test_undo_stress: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
