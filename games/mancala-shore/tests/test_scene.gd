extends SceneTree
## Scene flow on the real main scene: one real move through main's own methods,
## save and resume, the Menu's single Reduce motion switch, the win state, and every
## QA mode. Runs headless, so playback and the computer's pause are synchronous.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Display = preload("res://scripts/kit/display.gd")
const SAVE := "user://playtest_v1.json"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _load_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


func _clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _write_raw(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _run() -> void:
	_clear_save()
	Display.clear_saved()
	var scene := _load_scene()
	await process_frame
	_check_first_game(scene)
	_check_undo_and_confirm(scene)
	await _check_resume()
	await _check_menu_and_qa_modes()
	await _check_bad_saves()
	_clear_save()
	Display.clear_saved()
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_first_game(scene: Node) -> void:
	expect(scene.page != null and scene.page.get_child_count() > 2, "scene builds controls")
	scene.qa_reset(5)
	expect(scene.turn == 0 and not scene.finished and R.total_stones(scene.board) == 48, "a fresh game starts with your move and 48 stones")
	expect(scene.coach_step == 0 or scene.coach_step == 3, "coach state is a valid step")
	var p: int = R.legal(scene.board, 0)[0]
	scene._on_pit(p)
	expect(scene.preview_pit == p and scene.moves == 0, "the first tap previews where the stones land")
	scene._on_pit(p)
	expect(scene.moves >= 1 and scene.preview_pit == -1, "the second tap on the same pit sows")
	expect(R.total_stones(scene.board) == 48 and not scene.busy, "a real move conserves stones and the reply has played")
	expect(scene.turn == 0 or scene.turn == 1, "turn is always a valid side")


func _check_undo_and_confirm(scene: Node) -> void:
	scene.qa_reset(6)
	var before: Array = scene.board.duplicate()
	var first: int = R.legal(scene.board, 0)[0]
	scene.set_landing_preview(false)
	scene._on_pit(first)
	expect(scene.moves >= 1, "a one-tap move plays when the landing preview is off")
	scene._undo()
	expect(scene.board == before and scene.moves == 0, "undo takes back your move and the reply")
	scene.set_landing_preview(true)
	scene._on_pit(R.legal(scene.board, 0)[0])
	scene._on_pit(R.legal(scene.board, 0)[0])
	scene._new_game_pressed()
	expect(scene.confirm_new and scene.moves > 0, "New game asks for confirmation mid-game")
	scene._new_game_pressed()
	expect(scene.moves == 0 and not scene.confirm_new, "a second New game press starts over")
	scene.qa_reset(6)
	scene._hint()
	expect(R.legal(scene.board, 0).has(scene.hint_pit), "hint rings a legal pit")
	scene.set_landing_preview(true)


func _check_resume() -> void:
	var scene := _load_scene()
	await process_frame
	scene.qa_reset(8)
	scene._on_pit(R.legal(scene.board, 0)[0])
	scene._on_pit(R.legal(scene.board, 0)[0])
	scene.persist()
	var saved: Dictionary = scene.read_data()
	expect(saved.get("board") == scene.board, "save readback matches the board")
	var board_before: Array = scene.board.duplicate()
	var turn_before: int = scene.turn
	var moves_before: int = scene.moves
	scene.queue_free()
	await process_frame
	var again := _load_scene()
	await process_frame
	expect(again.board == board_before and again.moves == moves_before, "a fresh scene resumes the saved game")
	expect(again.turn == turn_before, "a fresh scene resumes whose turn it is")
	again.queue_free()
	await process_frame


func _check_menu_and_qa_modes() -> void:
	var scene := _load_scene()
	await process_frame
	scene.qa_reset(4)
	scene._open_menu(false)
	expect(scene.find_children("ReduceMotionToggle", "CheckButton", true, false).size() == 1, "the Menu has exactly one Reduce motion switch")
	scene._close_sheets()
	scene.set_reduced_motion(true)
	expect(scene.motion.reduced_motion and scene.read_data().get("reduced_motion") == true, "reduced motion is applied and saved")
	scene.set_reduced_motion(false)
	scene.choose_opponent(2)
	expect(scene.next_opponent == 2, "choosing a neighbour sets the next game's opponent")
	scene.choose_opponent(0)
	scene.choose_stones(3)
	expect(scene.next_stones == 3, "choosing a quick game sets three stones per pit")
	scene.choose_stones(4)
	scene._close_sheets()

	scene.qa_mode("mid")
	expect(scene.moves >= 4 and scene.turn == 0 and not scene.finished, "mid mode is a game in progress with your move")
	scene.qa_mode("capture")
	expect(scene.narration.begins_with("You captured 6"), "capture mode narrates a six-stone capture")
	expect(scene.turn == 1 and R.total_stones(scene.board) == 48, "capture mode holds the computer's turn with stones conserved")
	scene.qa_mode("preview")
	expect(scene.preview_pit >= 0 and scene.moves == 0, "preview mode shows a previewed pit before any sowing")
	scene.qa_mode("menu")
	expect(scene.sheet_layer.get_child_count() > 0, "menu mode opens the Menu sheet")
	scene._close_sheets()
	scene.qa_mode("win")
	expect(scene.finished and R.game_over(scene.board), "win mode reaches a finished state")
	expect(scene.board[6] == 29 and scene.board[13] == 19, "win mode finishes 29 to 19")
	expect(int(scene.wins[1]) == 1, "the win against Tomas is recorded")
	expect(scene.sheet_layer.get_child_count() > 0, "the result card opens on a finished game")
	var look: Button = null
	for node in scene.sheet_layer.find_children("*", "Button", true, false):
		if (node as Button).text == "Look at the board":
			look = node
	expect(look != null, "the win card offers Look at the board")
	if look != null:
		look.emit_signal("pressed")
	expect(scene.sheet_layer.get_child_count() == 0, "Look at the board dismisses the win card")
	expect(scene.finished and not scene.new_btn.disabled, "the finished board stays up with New game enabled")
	scene._new_game_pressed()
	expect(not scene.finished and scene.moves == 0 and R.total_stones(scene.board) == 48, "New game starts a fresh game after the win")
	scene.qa_mode("launch")
	scene.queue_free()
	await process_frame


func _check_bad_saves() -> void:
	_write_raw("not json at all")
	var scene := _load_scene()
	await process_frame
	expect(scene.turn == 0 and R.total_stones(scene.board) == 48 and not scene.finished, "a corrupt save loads as a fresh game")
	scene.queue_free()
	await process_frame
	_write_raw('{"version":1,"state":{"board":[1,2,3],"turn":0,"finished":true}}')
	scene = _load_scene()
	await process_frame
	expect(R.total_stones(scene.board) == 48 and not scene.finished, "a malformed board loads as a fresh game")
	scene.queue_free()
	await process_frame
	_write_raw('{"version":1,"state":{"board":[0,0,0,0,0,0,0,0,0,0,0,0,0,0],"turn":1,"stones":4,"finished":false}}')
	scene = _load_scene()
	await process_frame
	expect(not scene.busy or scene.finished or scene.turn == 0, "an empty board does not wedge the game")
	scene.queue_free()
	await process_frame
	_clear_save()
	var fresh := _load_scene()
	await process_frame
	expect(fresh.coach_step == 0, "a first launch starts the three-step coach")
	fresh.queue_free()
	await process_frame
