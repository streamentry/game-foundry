extends SceneTree
## Recap and next neighbour on the real main scene: per-game capture and extra-turn
## stats, their undo, persistence and old saves, and the result card's buttons.
const Recap = preload("res://scripts/recap.gd")
const SaveFile = preload("res://scripts/save_file.gd")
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


func _load_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	return scene


func _drop(scene: Node) -> void:
	root.remove_child(scene)
	scene.queue_free()
	await process_frame


func _run() -> void:
	_clear_save()
	Display.clear_saved()
	_check_pure()
	var scene := await _load_scene()
	_check_capture_and_undo(scene)
	_check_extra_turn(scene)
	scene = await _check_persistence(scene)
	_check_result_card_next(scene)
	_check_result_card_no_next(scene)
	scene.sheets.close_all()
	await _drop(scene)
	_clear_save()
	Display.clear_saved()
	print("recap checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_pure() -> void:
	expect(Recap.recap_line(0, 0) == "No captures or extra turns this time.", "recap_line gives the empty sentence")
	expect(Recap.recap_line(7, 4) == "Your best capture: 7 · Extra turns: 4", "recap_line gives the stats sentence")
	expect(Recap.next_neighbour(0, 0) == 1, "beating Ines offers Tomas")
	expect(Recap.next_neighbour(1, 0) == 2, "beating Tomas offers Odile")
	expect(Recap.next_neighbour(2, 0) == -1, "beating Odile offers no neighbour")
	expect(Recap.next_neighbour(0, 1) == -1, "a loss offers no neighbour")
	expect(Recap.next_neighbour(0, -1) == -1, "a draw offers no neighbour")


## Sets a valid 48-stone board (stores hold the spare stones) and a player's turn.
func _fixture(scene: Node, b: Array, opponent: int) -> void:
	scene.sheets.close_all()
	scene.qa_reset(41)
	scene.set_landing_preview(false)
	scene.hold_cpu = true
	scene.opponent = opponent
	scene.board = b.duplicate()
	scene.shown = b.duplicate()
	scene.turn = 0
	scene.finished = false
	scene.busy = false
	scene.moves = 0
	scene.history.clear()
	scene.best_capture = 0
	scene.extra_turns = 0
	scene.render()


func _check_capture_and_undo(scene: Node) -> void:
	# Pit 0 sows into empty pit 1 and takes the five opposite in pit 11: a capture of 6.
	_fixture(scene, [1, 0, 0, 1, 0, 0, 30, 0, 0, 0, 0, 5, 4, 7], 0)
	scene._on_pit(0)
	expect(scene.best_capture == 6, "a capture of 6 sets best_capture: %d" % scene.best_capture)
	# A held computer leaves the turn at 1, so reopen the player's turn to undo.
	scene.turn = 0
	scene._undo()
	expect(scene.best_capture == 0, "undo restores best_capture: %d" % scene.best_capture)


func _check_extra_turn(scene: Node) -> void:
	# Pit 2 holds four stones and its last stone reaches the store: an extra turn.
	_fixture(scene, [0, 0, 4, 0, 0, 0, 30, 0, 0, 0, 0, 0, 1, 13], 0)
	scene._on_pit(2)
	expect(scene.extra_turns == 1, "an extra turn counts once: %d" % scene.extra_turns)
	expect(scene.turn == 0, "the extra turn keeps the player's turn")


## Saves after a capture, reloads a new scene, and then checks an old save without the keys.
func _check_persistence(scene: Node) -> Node:
	_fixture(scene, [1, 0, 0, 1, 0, 0, 30, 0, 0, 0, 0, 5, 4, 7], 0)
	scene._on_pit(0)
	scene.persist()
	await _drop(scene)
	var reloaded := await _load_scene()
	expect(reloaded.best_capture == 6, "best_capture survives a reload: %d" % reloaded.best_capture)
	var s: Dictionary = SaveFile.read()
	s.erase("best_capture")
	s.erase("extra_turns")
	SaveFile.write(s)
	await _drop(reloaded)
	reloaded = await _load_scene()
	expect(reloaded.best_capture == 0 and reloaded.extra_turns == 0, "an old save loads with zero stats")
	return reloaded


func _find_button(n: Node, text: String) -> Button:
	for c in n.get_children():
		if c is Button and c.text == text:
			return c
		var hit := _find_button(c, text)
		if hit != null:
			return hit
	return null


func _has_label(n: Node, needle: String) -> bool:
	for c in n.get_children():
		if c is Label and c.text.contains(needle):
			return true
		if _has_label(c, needle):
			return true
	return false


func _button_texts(n: Node, out: Array) -> Array:
	for c in n.get_children():
		if c is Button:
			out.append(c.text)
		_button_texts(c, out)
	return out


func _check_result_card_next(scene: Node) -> void:
	# Your move lands the last stone in your store, emptying your side: you win vs Ines.
	_fixture(scene, [0, 0, 0, 0, 0, 1, 40, 0, 0, 0, 0, 0, 1, 6], 0)
	scene._on_pit(5)
	expect(scene.finished, "the fixture ends the game")
	expect(_has_label(scene.sheet_layer, "Extra turns: 1"), "the result card shows the recap line")
	var next := _find_button(scene.sheet_layer, "Play Tomas next")
	expect(next != null, "the result card offers Play Tomas next")
	if next != null:
		next.pressed.emit()
	expect(scene.opponent == 1 and not scene.finished, "Play Tomas next starts a game against Tomas")


func _check_result_card_no_next(scene: Node) -> void:
	# The same win against Odile, the last neighbour: no next neighbour is offered.
	_fixture(scene, [0, 0, 0, 0, 0, 1, 40, 0, 0, 0, 0, 0, 1, 6], 2)
	scene._on_pit(5)
	expect(scene.finished, "the Odile fixture ends the game")
	var texts := _button_texts(scene.sheet_layer, [])
	expect(texts.has("Play again"), "the result card keeps Play again: %s" % str(texts))
	var offers_next := false
	for t in texts:
		if t.begins_with("Play ") and t != "Play again":
			offers_next = true
	expect(not offers_next, "no next neighbour after Odile: %s" % str(texts))
