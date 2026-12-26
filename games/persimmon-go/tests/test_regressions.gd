extends SceneTree
## The defects an independent review broke the game with on 2026-12-26, each as a check.
## Prints checks=N failures=M.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0
var scene: Node = null


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		push_error("FAIL: regression watchdog")
		quit(1))
	call_deferred("_run")


func _open() -> void:
	if scene != null:
		scene.queue_free()
		await process_frame
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:
		await process_frame
	scene.instant = true
	scene.sheets.close_sheets()


func _fresh() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	await _open()


## A game against Otis at its count: a black wall, a white wall and a lost white stone.
func _at_count(two: bool = true) -> void:
	scene.data["two"] = two
	scene.data["level"] = "steady"
	scene.new_game()
	scene.me = 0
	var log: Array = []
	for r in 9:
		log.append_array([r * 9 + 3, r * 9 + 5])
	log.append_array([R.PASS, 10, R.PASS, R.PASS])  # white leaves a lone stone in black's area
	scene.st = R.replay(0, log)
	scene.count.begin()
	scene.persist()
	scene.render()


func _run() -> void:
	root.size = Vector2i(390, 844)
	await _fresh()
	await _interrupted_count()
	await _position_after_count()
	await _proposal_is_kept()
	await _save_chapter()
	await _stale_solved()
	await _game_kept_from_position()
	await _counted_once()
	await _undo_after_play_on()
	await _colours_in_positions()
	await _true_sentences()
	await _small_things()
	scene.queue_free()
	Save.write(Save.defaults())
	print("regression checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _interrupted_count() -> void:
	_at_count()
	scene.instant = false
	scene.on_last()
	expect(scene.count.running, "the fill runs")
	expect(scene.mid_btn.disabled, "Play on is off during the fill")
	scene.on_mid()
	expect(bool(scene.st["counting"]), "Play on does nothing during the fill")
	scene.rebuild()
	expect(not scene.count.running and not scene.last_btn.disabled, "a new look during the fill leaves Count usable")
	scene.on_last()
	scene.open_position(4)
	expect(not scene.count.running, "opening a position ends the fill")
	scene.instant = true
	scene.tap_point(0)
	expect(not bool(scene.data["counted"]) and int(scene.data["two_played"]) == 0, "nothing is recorded by a tap in a position")
	await process_frame


func _position_after_count() -> void:
	await _fresh()
	_at_count()
	scene.on_last()
	scene.sheets.close_sheets()
	expect(bool(scene.data["counted"]), "the game is counted")
	scene.open_position(0)
	expect(not scene.mid_btn.disabled and scene.last_btn.text == "Next", "a position after a counted game has its own buttons")
	scene.tap_point(31)
	scene.tap_point(31)
	expect(scene.position_solved and 0 in scene.data["solved"], "a position can be solved after a counted game")
	await process_frame


func _proposal_is_kept() -> void:
	await _fresh()
	_at_count()
	expect(10 in scene.dead, "the lost stone is proposed")
	await _open()
	expect(10 in scene.dead and bool(scene.st["counting"]), "the proposal survives a restart")
	scene.count.tap(3)
	await _open()
	expect(3 in scene.dead and 10 in scene.dead, "a changed group survives a restart")
	var text := Save.backup(scene.data)
	scene.adopt_backup(text)
	expect(3 in scene.dead, "a changed group survives a backup")
	scene.open_position(2)
	scene.play_nell()
	expect(3 in scene.dead and bool(scene.st["counting"]), "a changed group survives a visit to the positions")
	# Closed while the proposal was still being worked out.
	_at_count()
	var raw: Dictionary = scene.data.duplicate(true)
	raw["dead"] = []
	raw["proposed"] = false
	Save.write(raw)
	await _open()
	expect(10 in scene.dead, "a proposal cut short is worked out again")


func _save_chapter() -> void:
	await _fresh()
	for i in range(20, 30):
		scene.pos_play.open(i)
		for k in 6:
			var p: int = Problems.hint(i, scene.st) if Problems.status(i, scene.st) == "play" else -1
			if p < 0:
				break
			scene.commit(p)
		expect(scene.position_solved and i in scene.data["solved"], "position %d of the Save chapter is recorded" % i)


func _stale_solved() -> void:
	scene.pos_play.open(0)
	scene.commit(31)
	expect(scene.position_solved, "solved")
	scene.pos_play.open(5)
	expect(not scene.position_solved and not scene.mid_btn.disabled, "the next position starts unsolved")
	expect(not Words.status(scene).begins_with("Solved"), "and does not say it is solved")
	scene.pos_play.open(0)
	scene.commit(31)
	scene.on_undo()
	expect(not scene.position_solved, "Undo opens a solved position again")
	await process_frame


func _game_kept_from_position() -> void:
	await _fresh()
	scene.data["two"] = true
	scene.new_game()
	scene.commit(40)
	scene.commit(38)
	scene.open_position(1)
	expect(scene.nell_btn.visible, "there is a way back to a game in progress")
	scene.set_up({"level": "sharp", "two": false}, false, "NewGame")
	expect(scene.sheet_layer.get_child_count() > 0 and (scene.data["log"] as Array).size() == 2, "a game in progress is not replaced without asking, also from a position")
	scene.sheets.close_sheets()
	scene.play_nell()
	expect(not scene.in_position() and (scene.st["log"] as Array).size() == 2, "the way back shows the game")
	expect(not scene.nell_btn.visible, "the way back is not offered inside a game")
	await _fresh()
	scene.data["two"] = true
	scene.data["level"] = "sharp"
	scene.data["solved"] = [0, 1, 2]
	scene.open_position(3)
	scene.play_nell()
	expect(not bool(scene.data["two"]) and scene.data["level"] == "gentle", "Play Nell plays Nell")


func _counted_once() -> void:
	await _fresh()
	_at_count()
	scene.on_last()
	scene.sheets.close_sheets()
	expect(int(scene.data["two_played"]) == 1, "one game is recorded")
	scene.on_undo()
	expect(bool(scene.data["counted"]) and scene.undo_btn.disabled, "a counted game is over")
	scene.on_last()
	expect(int(scene.data["two_played"]) == 1, "it is not recorded twice")
	await process_frame


func _undo_after_play_on() -> void:
	await _fresh()
	_at_count()
	scene.play_on()
	expect(not bool(scene.st["counting"]), "play goes on")
	scene.on_undo()
	expect(not bool(scene.st["counting"]), "Undo after Play on goes back to the board, not to an empty count")
	expect(not R.PLAY_ON in scene.st["log"], "and drops Play on")
	await process_frame


func _colours_in_positions() -> void:
	await _fresh()
	scene.me = 1
	scene.open_position(0)
	expect(scene.side_name(0) == "You" and scene.side_name(1) == "White", "you are black in every position")
	expect(scene.tray.bowls[0]["name"].text == "You" and scene.tray.bowls[0]["bowl"].heap_colour == 1, "the left bowl is yours and black")
	await process_frame


func _true_sentences() -> void:
	await _fresh()
	for i in Problems.count():
		for p in R.legal_moves(Problems.start(i)).slice(0, 40):
			if Problems.region_of(i).size() > 0 and not p in Problems.region_of(i):
				continue
			if Problems.works(i, Problems.start(i), p):
				continue
			scene.pos_play.open(i)
			scene.commit(p)
			var line: String = Words.status(scene)
			var there: bool = scene.st["board"][int(Problems.LIST[i]["mark"])] != 0
			expect(not (line == "White takes the marked stones." and there), "position %d, point %d: the marked stones are said to be taken and are not" % [i, p])
			break
	scene.pos_play.open(0)
	scene.drag_point(40)
	expect(scene.ghost == -1 and Words.status(scene) == "That point is taken.", "a finger over a stone says so")
	scene.data["two"] = true
	scene.new_game()
	scene.tap_point(40)
	expect(Words.status(scene).begins_with("4 breaths"), "two players see the breaths too")
	await process_frame


func _small_things() -> void:
	await _fresh()
	scene.data["log"] = [1]
	scene.data["level"] = "gentle"
	scene.new_game()
	scene.me = 1
	scene.st = R.play(R.new_game(0), 40)
	scene.render()
	expect(scene.undo_btn.disabled, "nothing to undo before your first move as white")
	scene.pos_play.open(10)
	for p in R.legal_moves(scene.st):
		if not Problems.works(10, scene.st, p):
			scene.commit(p)
			break
	scene.on_mid()
	expect(Words.status(scene) == "This line is over. Undo takes it back.", "Hint in a lost line says what to do")
	expect(scene.pos_play.next_unsolved(30) == 31, "Next goes on from here, not back to the first")
	var bad := Save.defaults()
	bad["mode"] = 3.5
	expect(not Save.clean(bad).is_empty(), "a damaged save still loads")
