extends SceneTree
## Two players on one phone (two_player mode) through main.gd's own methods on the real
## scene: the Menu switch, turns by taps, refusals, undo, hint, a whole game by taps, the
## save round trip, the neighbour regression, the QA modes and the two-player copy.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const AI = preload("res://scripts/ai.gd")
const MAIN := "res://scenes/main.tscn"
const PLY_CAP := 400

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(540.0)
	watchdog.timeout.connect(func() -> void:
		push_error("two-player test watchdog")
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


## Taps a whole move: the piece, then each square of its path.
func _tap(scene, mv: Dictionary) -> void:
	var path: Array = mv["path"]
	scene.tap_square(path[0])
	for k in range(1, path.size()):
		scene.tap_square(path[k])


## The first button whose accessibility name is `label`, or null.
func _button(scene, label: String) -> Button:
	for node in scene.find_children("*", "Button", true, false):
		if str(node.get("accessibility_name")) == label:
			return node as Button
	return null


## True when some visible-or-not label in the scene has exactly this text.
func _has_label(scene, text: String) -> bool:
	for node in scene.find_children("*", "Label", true, false):
		if str(node.get("text")) == text:
			return true
	return false


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var scene := _spawn()
	await _settle(4)
	scene.qa_reset(1)

	# 1. Menu: the two-player button sets the next-game flag only; the game in play is unchanged.
	scene.open_menu(false)
	await _settle(3)
	var two_btn := _button(scene, "Two players on one phone")
	expect(two_btn != null, "the Menu has a Two players on one phone button")
	if two_btn != null:
		two_btn.pressed.emit()
	expect(scene.next_two_player and not scene.two_player, "the Two players button sets next_two_player and not the current game")
	expect(scene.to_move == R.DARK and scene.history.size() == 1, "the game in play is unaffected by the Two players button")
	scene.new_game_confirmed()
	expect(scene.two_player, "after a new game the two-player mode is on")
	scene.open_menu(false)
	await _settle(3)
	expect(_has_label(scene, "Changes start with your next game. This game is two players."), "the Menu explains that this game is two players")
	scene.sheets.close_all()

	# 2. Dark moves by taps; the computer does not answer.
	var dark_first: Dictionary = R.legal_moves(scene.board, R.DARK, true)[0]
	_tap(scene, dark_first)
	expect(scene.history.size() == 2 and scene.to_move == R.LIGHT, "Dark's tapped move is recorded and Light is to move")
	expect(not scene.ai_wait, "no computer move is scheduled in two-player mode")
	var after_dark: Array = scene.board.duplicate()
	await _settle(12)
	expect(scene.board == after_dark and scene.history.size() == 2 and scene.to_move == R.LIGHT, "the board does not change while Light is to move")

	# 3. Light moves by taps and the turn returns to Dark.
	var light_move: Dictionary = R.legal_moves(scene.board, R.LIGHT, true)[0]
	var before_light: Array = scene.board.duplicate()
	_tap(scene, light_move)
	expect(scene.board == R.apply(before_light, light_move), "Light's tapped move is played on the board")
	expect(scene.history.size() == 3 and scene.to_move == R.DARK, "after Light's move the turn returns to Dark")

	# 4. Tapping a Light piece on Dark's turn is refused and changes nothing.
	var light_piece: int = scene.board.find(-1)
	var before_refused: Array = scene.board.duplicate()
	scene.tap_square(light_piece)
	expect(scene.note == "It is Dark's turn.", "a Light piece tapped on Dark's turn is refused with \"It is Dark's turn.\"")
	expect(scene.board == before_refused and scene.selected < 0 and scene.to_move == R.DARK, "the refused tap changes nothing")

	# 5. Undo takes back Light's move, then Dark's.
	scene.undo()
	expect(scene.history.size() == 2 and scene.to_move == R.LIGHT and scene.board == after_dark, "undo after Light's move restores the position with Light to move")
	scene.undo()
	expect(scene.history.size() == 1 and scene.to_move == R.DARK and scene.board == R.start(), "a second undo returns to the start with Dark to move")

	# 6. Hint on Light's turn: a path from a Light piece and a Light note.
	scene.new_game()
	_tap(scene, R.legal_moves(scene.board, R.DARK, true)[0])
	scene.hint()
	expect(scene.hint_path.size() >= 2, "the hint gives a path on Light's turn")
	if scene.hint_path.size() >= 2:
		expect(scene.board[scene.hint_path[0]] < 0, "the hinted path starts on a Light piece")
	expect(scene.note.begins_with("Hint for Light"), "the hint note starts \"Hint for Light\"")
	expect(not scene.note.contains("Rosa") and not scene.note.contains("June") and not scene.note.contains("Walt"), "the two-player hint names no neighbour")

	# 7. A whole game by taps, both sides chosen by the Walt-level computer.
	scene.new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var wins_before: Array = scene.wins.duplicate()
	var losses_before: Array = scene.losses.duplicate()
	var draws_before: Array = scene.draws.duplicate()
	var plies := 0
	while not scene.over and plies < PLY_CAP:
		var pick: Dictionary = AI.choose(scene.board, scene.to_move, scene.jumps_required, 1, rng)
		var mv: Dictionary = pick["move"]
		if mv.is_empty():
			break
		_tap(scene, mv)
		plies += 1
	expect(scene.over, "a whole two-player game played by taps ends within %d plies (played %d)" % [PLY_CAP, plies])
	expect(scene.result in ["dark", "light", "draw"], "the result is dark, light or draw (got \"%s\")" % scene.result)
	expect(scene.wins == wins_before and scene.losses == losses_before and scene.draws == draws_before, "a two-player game leaves wins, losses and draws unchanged")
	await _settle(6)

	# 8. Save round trip: Light to move mid-game survives a fresh scene, and nobody moves on load.
	scene.new_game()
	_tap(scene, R.legal_moves(scene.board, R.DARK, true)[0])
	scene.persist()
	var board_now: Array = scene.board.duplicate()
	await _free(scene)
	scene = _spawn()
	await _settle(4)
	expect(scene.two_player, "a fresh scene resumes two-player mode")
	expect(scene.board == board_now and scene.to_move == R.LIGHT, "a fresh scene resumes the same board with Light to move")
	expect(not scene.ai_wait, "the computer does not move on load in two-player mode")
	await _settle(10)
	expect(scene.board == board_now and scene.to_move == R.LIGHT, "the board is still unchanged after the scene settles")

	# 9. Regression: a neighbour game still answers with the computer.
	scene.pick_neighbour(0)
	scene.new_game_confirmed()
	expect(not scene.two_player and not scene.next_two_player, "picking a neighbour turns two-player mode off")
	_tap(scene, R.legal_moves(scene.board, R.DARK, true)[0])
	expect(scene.ai_wait and scene.to_move == R.LIGHT, "a neighbour game schedules the computer reply after your move")
	await _settle(6)
	expect(scene.history.size() == 3 and scene.to_move == R.DARK and not scene.ai_wait, "the neighbour replied and it is your move")
	await _free(scene)

	# 10. QA modes.
	scene = _spawn()
	await _settle(3)
	scene.qa_mode("two")
	await _settle(3)
	expect(scene.two_player and scene.history.size() == 6 and scene.to_move == R.LIGHT and not scene.ai_wait, "two mode plays five plies by taps and leaves Light to move")
	await _free(scene)

	scene = _spawn()
	await _settle(3)
	scene.qa_mode("two_win")
	await _settle(3)
	expect(scene.over and scene.result == "light", "two_win ends with the result light")
	expect(_has_label(scene, "Light wins."), "the two_win result sheet says \"Light wins.\"")
	await _free(scene)

	# 11. Copy in two-player mode names Dark and Light only.
	scene = _spawn()
	await _settle(3)
	scene.qa_reset(2)
	scene.next_two_player = true
	scene.new_game()
	_tap(scene, R.legal_moves(scene.board, R.DARK, true)[0])
	await _settle(2)
	expect(scene.status_label.text == "Light to move.", "the status line says \"Light to move.\" (got \"%s\")" % scene.status_label.text)
	expect(scene.opp_plaque.title.text.begins_with("Light") and scene.you_plaque.title.text.begins_with("Dark"), "the plaques name Light on top and Dark at the bottom")
	var names_ok := true
	for node in scene.find_children("*", "Control", true, false):
		var text := str(node.get("text")) + " " + str(node.get("accessibility_name"))
		for bad in ["Your move.", "June", "Walt", "Rosa", "your "]:
			if text.contains(bad):
				names_ok = false
	expect(names_ok, "no two-player text shows \"Your move.\", a neighbour name or \"your\"")
	await _free(scene)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("two players checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
