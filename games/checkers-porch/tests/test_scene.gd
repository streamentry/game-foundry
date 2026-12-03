extends SceneTree
## Scene behaviour through main.gd's own methods: a real move by taps, the computer's
## reply, save and resume, undo, the Menu switch, every QA mode, and corrupt-save fallback.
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


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var scene := _spawn()
	await _settle(4)
	expect(scene.page != null and scene.page.get_child_count() > 2, "scene builds its controls")
	scene.qa_reset(1)

	# One real move by taps: select a piece, then its destination.
	var first: Dictionary = R.legal_moves(scene.board, R.DARK, true)[0]
	scene.tap_square(first["path"][0])
	expect(scene.selected == first["path"][0], "tapping a movable piece selects it")
	scene.tap_square(first["path"][1])
	expect(scene.history.size() == 2 and scene.to_move == R.LIGHT, "the move is recorded and the computer is to move")
	expect(scene.ai_wait, "the computer is thinking after your move")
	await _settle(5)
	expect(scene.history.size() == 3 and scene.to_move == R.DARK and not scene.ai_wait, "the computer replied and it is your move")
	expect(R.legal_moves(R.start(), R.DARK, true).has(first), "the tapped move was a legal opening move")

	# Save, read back, resume in a fresh scene.
	scene.persist()
	var saved: Dictionary = scene.read_data()
	expect(saved.has("history") and saved["history"].size() == 3, "the save holds the game history")
	var board_now: Array = scene.board.duplicate()
	await _free(scene)
	scene = _spawn()
	await _settle(4)
	expect(scene.board == board_now and scene.history.size() == 3 and scene.to_move == R.DARK, "a fresh scene resumes the saved game")

	# Undo takes back your move and the reply.
	scene.undo()
	expect(scene.history.size() == 1 and scene.to_move == R.DARK and scene.board == R.start(), "undo takes back the move and the reply")

	# The Menu holds exactly one Reduce motion switch.
	scene.open_menu(false)
	await _settle(3)
	expect(scene.find_children("ReduceMotionToggle", "CheckButton", true, false).size() == 1, "the Menu has exactly one Reduce motion switch")
	scene.sheets.close_all()
	await _free(scene)

	# QA modes run and reach their states.
	scene = _spawn()
	await _settle(3)
	scene.qa_mode("mid")
	expect(scene.moves_made == 3 and scene.history.size() == 7, "mid mode plays six plies through the game's own moves")
	await _free(scene)

	scene = _spawn()
	await _settle(3)
	scene.qa_mode("crown")
	expect(scene.kings_made == 1 and scene.note == "Crowned. Your king is free.", "crown mode crowns a man and says so")
	await _free(scene)

	scene = _spawn()
	await _settle(3)
	scene.qa_mode("jump")
	expect(scene.note == P.JUMP_REQUIRED and scene.selected < 0, "jump mode refuses a non-jumping tap with the reason")
	await _free(scene)

	scene = _spawn()
	await _settle(3)
	scene.qa_mode("win")
	expect(scene.over and scene.result == "win" and scene.wins[scene.opponent] == 1, "win mode finishes a won game and records it")
	expect(scene.fewest[scene.opponent] == 31 and scene.kings_made == 2, "the quickest win is recorded in moves, with the kings crowned")
	await _free(scene)

	scene = _spawn()
	await _settle(3)
	scene.qa_mode("menu")
	expect(scene.find_children("ReduceMotionToggle", "CheckButton", true, false).size() == 1, "menu mode opens the Menu")
	await _free(scene)

	# A corrupt save or a malformed state loads as a fresh game.
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	scene = _spawn()
	await _settle(3)
	expect(scene.history.size() == 1 and scene.to_move == R.DARK and not scene.over, "a corrupt save loads as a fresh game")
	await _free(scene)

	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": {"history": "x", "opponent": 9, "wins": [1, 2]}}))
	f.close()
	scene = _spawn()
	await _settle(3)
	expect(scene.history.size() == 1 and scene.opponent == 0 and scene.wins == [0, 0, 0], "a malformed save loads with defaults")
	await _free(scene)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
