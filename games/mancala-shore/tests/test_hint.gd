extends SceneTree
## Hint explanations: the pure hint_reason sentence for three fixtures, and the real
## main scene's _hint(), which must leave the game untouched and store the path.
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


func _clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _run() -> void:
	_clear_save()
	Display.clear_saved()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	_check_reasons(scene)
	_check_hint_on_real_game(scene)
	_check_path_clears_after_move(scene)
	_clear_save()
	Display.clear_saved()
	print("hint checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_reasons(scene: Node) -> void:
	# (a) Pit 2 holds 4 stones: 3, 4, 5, then the store. Extra turn.
	var extra: Array = [0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var text: String = scene.hint_reason(extra, 2)
	expect(text.contains("go again"), "an extra-turn hint says you go again: " + text)
	expect(text.begins_with("%s would sow from pit 3:" % AI.NAMES[2]), "the reason names the hinter and the 1-based pit")
	# (b) Pit 0 has one stone into empty pit 1, opposite pit 11 holds 5: capture of 6.
	var capture: Array = [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0]
	text = scene.hint_reason(capture, 0)
	expect(text.contains("captures 6"), "a capture hint names the captured count: " + text)
	# (c) Pit 5 holds 2 stones: store, then the first opponent pit. Ends on their side.
	var across: Array = [0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0]
	text = scene.hint_reason(across, 5)
	expect(text.contains("side"), "a sow ending on the opponent side says so: " + text)
	# Plain sow that stays on your side keeps the stones moving.
	var plain: Array = [3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	text = scene.hint_reason(plain, 0)
	expect(text.contains("toward your store"), "an own-side sow gets the plain sentence: " + text)


func _check_hint_on_real_game(scene: Node) -> void:
	scene.qa_reset(5)
	var board_before: Array = scene.board.duplicate()
	var moves_before: int = scene.moves
	var turn_before: int = scene.turn
	scene._hint()
	expect(scene.board == board_before and scene.moves == moves_before and scene.turn == turn_before, "a hint changes neither board, moves nor turn")
	expect(R.legal(scene.board, 0).has(scene.hint_pit), "the hint is a legal pit")
	var path: Array = R.sow(scene.board, 0, scene.hint_pit)["path"]
	expect(scene.hint_path == path, "the scene stores the hinted sowing path")
	expect(scene.board_view.hint_path == path, "the board view receives the hinted path")
	expect(scene.narration == "Try pit %d." % (scene.hint_pit + 1), "the status line shows the move only: " + scene.narration)
	expect(scene.hint_why.begins_with("%s would sow from pit" % AI.NAMES[2]), "the reason is kept for the Why? line: " + scene.hint_why)
	expect(scene.hint_why == scene.hint_reason(scene.board, scene.hint_pit), "Why? is exactly the hint sentence")
	expect(scene.why_text() == scene.hint_why, "why_text returns the sentence while a hint is showing")


func _check_path_clears_after_move(scene: Node) -> void:
	scene.qa_reset(5)
	scene._hint()
	expect(not scene.hint_path.is_empty(), "the path is set before a move")
	var move: int = R.legal(scene.board, 0)[0]
	scene.set_landing_preview(false)
	scene._on_pit(move)
	expect(scene.hint_path.is_empty() and scene.hint_pit == -1, "a move clears the hint and its path")
	scene.set_landing_preview(true)
