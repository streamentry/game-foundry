extends SceneTree
## Undo stress: seeded player moves through main.gd's own tap path, each one taken back
## with undo() and checked against a full-state snapshot, then replayed so the game moves
## on. Ends with a save-and-resume round trip. The neighbour is driven by hand (qa_hold).
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const MAIN := "res://scenes/main.tscn"
const ITERATIONS := 1000
const SEED := 4242
const TIME_LIMIT_MS := 180000


func _initialize() -> void:
	var watchdog := create_timer(270.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: undo stress watchdog")
		quit(1))
	call_deferred("_run")


func _spawn() -> Node:
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	return scene


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _free(scene: Node) -> void:
	scene.queue_free()
	await _settle(2)


## Hash of everything undo() must restore.
func _snapshot(scene: Node) -> int:
	return str([scene.board, scene.to_move, scene.history.size(), scene.moves_made,
		scene.kings_made, scene.taken_by_you, scene.taken_by_them, scene.over]).hash()


## Reports a failure, leaves no save behind, and quits with code 1.
func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	print("undo stress FAIL: " + message)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	quit(1)


## One ply: the computer replies when it is light's turn, otherwise a random legal move.
func _play_ply(scene: Node, rng: RandomNumberGenerator) -> void:
	if scene.to_move == R.LIGHT:
		scene._ai_reply()
		return
	var moves: Array = R.legal_moves(scene.board, R.DARK, scene.jumps_required)
	var mv: Dictionary = moves[rng.randi_range(0, moves.size() - 1)]
	scene._select_move(mv)


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var scene := _spawn()
	await _settle(4)
	scene.qa_reset(SEED)
	scene.qa_hold = true
	scene.opponent = 0

	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var started := Time.get_ticks_msec()
	var undos := 0
	var games := 1

	for it in range(ITERATIONS):
		if Time.get_ticks_msec() - started > TIME_LIMIT_MS:
			_fail("exceeded %d ms at iteration %d" % [TIME_LIMIT_MS, it])
			return
		if scene.over:
			scene.new_game()
			games += 1
		var before := _snapshot(scene)
		var moves: Array = R.legal_moves(scene.board, R.DARK, scene.jumps_required)
		if moves.is_empty():
			_fail("iteration %d: no legal move for you in a game that is not over" % it)
			return
		var mv: Dictionary = moves[rng.randi_range(0, moves.size() - 1)]
		scene._select_move(mv)
		if not scene.over and scene.to_move == R.LIGHT:
			scene._ai_reply()
		if scene.over:
			continue
		if not scene._can_undo():
			_fail("iteration %d: undo unavailable on your turn with %d plies of history" % [it, scene.history.size()])
			return
		scene.undo()
		if _snapshot(scene) != before:
			_fail("iteration %d: undo did not restore the pre-move state" % it)
			return
		undos += 1
		# Replay the same move and the reply so the game advances.
		scene._select_move(mv)
		if not scene.over and scene.to_move == R.LIGHT:
			scene._ai_reply()
		if _snapshot(scene) == before:
			_fail("iteration %d: replaying the move did not advance the game" % it)
			return
		if not scene.over and scene.to_move != R.DARK:
			_fail("iteration %d: not your turn after the reply" % it)
			return

	# Resume round trip. A finished game starts a new one and plays three plies first.
	if scene.over:
		scene.new_game()
		for p in 3:
			if scene.over:
				break
			_play_ply(scene, rng)
	if not scene.over and scene.to_move == R.LIGHT:
		# A fresh scene would schedule the computer on its own, so save a Dark-to-move state.
		scene._ai_reply()
	var want_board: Array = scene.board.duplicate()
	var want_to_move: int = scene.to_move
	var want_over: bool = scene.over
	scene.persist()
	await _free(scene)

	scene = _spawn()
	await process_frame
	var got_board: Array = scene.board
	var got_to_move: int = scene.to_move
	if got_board != want_board or got_to_move != want_to_move or scene.over != want_over:
		_fail("resume: saved board/side %s/%d but the fresh scene has %s/%d" % [str(want_board), want_to_move, str(got_board), got_to_move])
		return
	await _free(scene)

	var elapsed := Time.get_ticks_msec() - started
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("undo stress iterations=%d undos=%d games=%d elapsed_ms=%d" % [ITERATIONS, undos, games, elapsed])
	if elapsed > TIME_LIMIT_MS:
		_fail("took %d ms, limit %d ms" % [elapsed, TIME_LIMIT_MS])
		return
	print("PASS undo stress")
	quit(0)
