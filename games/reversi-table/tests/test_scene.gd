extends SceneTree
## Scene behaviour through main.gd's own methods: a real move by taps, the computer's reply, save and
## resume, undo, the Menu switch, every QA mode, two-player turns and the corrupt-save fallback.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const P = preload("res://scripts/palette.gd")
const MAIN := "res://scenes/main.tscn"

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("scene test watchdog")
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


func _first_cell(board: Array, side: int) -> int:
	return int(R.legal_moves(board, side)[0]["cell"])


func _reduce_motion_count(scene: Node) -> int:
	return scene.find_children("ReduceMotionToggle", "CheckButton", true, false).size()


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var scene := _spawn()
	await _settle(4)
	expect(scene.page != null and scene.page.get_child_count() > 2, "scene builds its controls")
	scene.qa_reset(1)

	# One real move by taps; the computer replies after its pause.
	var first := _first_cell(scene.board, R.INK)
	scene.tap_cell(first)
	expect(scene.history.size() == 2 and scene.to_move == R.BONE, "a legal tap places the disc and gives the computer the move")
	expect(scene.board[first] == R.INK and scene.ai_wait, "the placed disc shows at once and the computer is thinking")
	await _settle(5)
	expect(scene.history.size() == 3 and scene.to_move == R.INK and not scene.ai_wait, "the computer replied and it is your move")

	# Save, read back, resume in a fresh scene.
	scene._persist()
	var saved: Dictionary = scene.read_data()
	expect(saved.has("history") and saved["history"].size() == 3, "the save holds the game history")
	var board_now: Array = scene.board.duplicate()
	await _free(scene)
	scene = _spawn()
	await _settle(4)
	expect(scene.board == board_now and scene.history.size() == 3 and scene.to_move == R.INK, "a fresh scene resumes the saved game")

	# Undo takes back your move and the reply.
	scene.undo()
	expect(scene.history.size() == 1 and scene.to_move == R.INK and scene.board == R.start(), "undo takes back the move and the reply")

	# The Menu holds exactly one Reduce motion switch.
	scene.open_menu(false)
	await _settle(3)
	expect(_reduce_motion_count(scene) == 1, "the Menu has exactly one Reduce motion switch")
	scene.sheets.close_all()
	await _free(scene)

	# QA modes reach their states.
	scene = _spawn()
	await _settle(3)
	scene.qa_mode("mid")
	expect(scene.history.size() >= 6 and not scene.over, "mid mode plays plies through the game's own moves")
	await _free(scene)

	scene = _spawn()
	await _settle(3)
	scene.qa_mode("pass")
	expect(scene.banner_on and scene.note.find("has no move") >= 0, "pass mode shows the pass banner in the status line")
	expect(scene.to_move == R.INK and not scene.over, "after the pass the player goes again")
	await _free(scene)

	scene = _spawn()
	await _settle(3)
	scene.qa_mode("corner")
	expect(P.CORNERS.has(scene.last_cell), "corner mode takes a corner")
	await _free(scene)

	scene = _spawn()
	await _settle(3)
	scene.qa_mode("win")
	expect(scene.over and scene.result != "", "win mode reaches a finished game")
	expect(scene.sheet_layer.get_child_count() > 0, "a finished game shows the result card")
	await _free(scene)

	scene = _spawn()
	await _settle(3)
	scene.qa_mode("menu")
	expect(_reduce_motion_count(scene) == 1, "menu mode opens the Menu")
	await _free(scene)

	scene = _spawn()
	await _settle(3)
	scene.qa_mode("help")
	expect(scene.sheet_layer.find_child("HelpClose", true, false) != null, "help mode opens the help sheet")
	await _free(scene)

	# Two players on one phone: turns alternate by tap and the computer never moves.
	scene = _spawn()
	await _settle(3)
	scene.qa_reset(31)
	scene.next_two = true
	scene.new_game()
	expect(scene.two_player and scene.to_move == R.INK, "two-player mode starts a game with Ink")
	scene.tap_cell(_first_cell(scene.board, R.INK))
	expect(scene.to_move == R.BONE and not scene.ai_wait, "two-player: Bone is to move and the computer does not think")
	await _settle(4)
	expect(scene.to_move == R.BONE and scene.history.size() == 2, "two-player: the computer never moves on its own")
	scene.tap_cell(_first_cell(scene.board, R.BONE))
	expect(scene.to_move == R.INK and scene.history.size() == 3, "two-player: Bone moves by tap and the turn returns to Ink")
	await _free(scene)

	# A corrupt save or a malformed state loads as a fresh game.
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	scene = _spawn()
	await _settle(3)
	expect(scene.history.size() == 1 and scene.to_move == R.INK and not scene.over, "a corrupt save loads as a fresh game")
	await _free(scene)

	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": {"history": "x", "level": 9, "board": [1, 2]}}))
	f.close()
	scene = _spawn()
	await _settle(3)
	expect(scene.history.size() == 1 and scene.opponent == 0 and scene.board == R.start(), "a malformed save loads with defaults")
	await _free(scene)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
