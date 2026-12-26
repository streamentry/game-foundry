extends SceneTree
## The real scene, driven through main's own methods and the same taps a person makes:
## launch and the first capture, every refusal says why, undo, resume in each phase, a corrupt
## save, a full game against the computer, the count and its result, and two players.
## Prints checks=N failures=M. Exit 1 on any failure.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("scene test watchdog")
		quit(1))
	call_deferred("_run")


func _fresh() -> Node:
	Save.write(Save.defaults())
	Display.clear_saved()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	root.size = Vector2i(390, 844)
	var scene := _fresh()
	await _settle(6)
	scene.instant = true
	test_launch_and_first_capture(scene)
	test_refusals_say_why(scene)
	await test_resume_each_phase(scene)
	test_corrupt_save_is_fresh(scene)
	scene.queue_free()
	await _settle()
	var game := _fresh()
	await _settle(6)
	game.instant = true
	test_full_game_against_computer(game)
	test_count_toggle_and_result(game)
	game.queue_free()
	await _settle()
	var two := _fresh()
	await _settle(6)
	two.instant = true
	test_two_players(two)
	two.queue_free()
	await _settle()
	var drag := _fresh()
	await _settle(6)
	drag.instant = true
	test_drag_and_pass_and_budget(drag)
	drag.queue_free()
	await _settle()
	Save.write(Save.defaults())
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_launch_and_first_capture(scene: Node) -> void:
	expect(scene.in_position() and scene.pos_index == 0, "first launch opens on position 0")
	expect(Problems.count() == 60, "sixty positions are in the list")
	var hint: int = Problems.hint(0, scene.st)
	expect(hint >= 0, "position 0 has a first move that works")
	scene.tap_point(hint)
	expect(scene.ghost == hint and scene.tray.sentence.text != "", "the first tap puts a ghost stone there")
	expect(scene.tray.sentence.text.contains("breath"), "the ghost says how many breaths it has")
	scene.tap_point(hint)
	expect(scene.position_solved and 0 in scene.data["solved"], "the second tap places it and the first step is solved")


func test_refusals_say_why(scene: Node) -> void:
	QaStage.reset(scene, 4)
	QaStage.play(scene, 3)
	scene.data["mode"] = "game"
	scene.pos_index = -1
	scene.st = R.replay(0, scene.data["log"])
	scene.persist()
	scene.render()
	var taken := -1
	for p in R.CELLS:
		if scene.st["board"][p] != R.EMPTY:
			taken = p
			break
	scene.tap_point(taken)
	expect(scene.warn == Words.refusal("taken"), "tapping a stone says the point is taken")
	scene.tap_point(-1)
	expect(scene.warn == Words.refusal("range"), "a tap off the lines says why")
	var empty := -1
	for p in R.CELLS:
		if scene.st["board"][p] == R.EMPTY and R.why_not(scene.st, p) == "":
			empty = p
			break
	scene.tap_point(empty)
	expect(scene.warn == "" and scene.ghost == empty, "a legal first tap clears the refusal and puts the ghost down")


func test_resume_each_phase(scene: Node) -> void:
	QaStage.reset(scene, 6)
	QaStage.play(scene, 7)
	var log_before: Array = scene.st["log"].duplicate()
	scene.persist()
	var again := _reopen()
	root.add_child(again)
	await _settle(6)
	expect(again.st["log"] == log_before and again.data["mode"] == "game", "a game in progress resumes with the same moves")
	again.queue_free()
	await _settle()
	QaStage.to_count(scene)
	scene.persist()
	var counting := _reopen()
	root.add_child(counting)
	await _settle(6)
	expect(counting.st["counting"] and counting.dead == scene.dead, "a count in progress resumes with its proposal")
	counting.queue_free()
	await _settle()
	Save.write(scene.data)


func test_corrupt_save_is_fresh(scene: Node) -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	var d := Save.read()
	expect(d["mode"] == "position" and d["pos"] == 0 and (d["log"] as Array).is_empty(), "a corrupt save loads as a fresh start")
	Save.write(Save.defaults())


func test_full_game_against_computer(game: Node) -> void:
	QaStage.reset(game, 11, "gentle")
	QaStage.play(game, 400, "steady")
	expect(game.st["counting"] or game.counted, "a full game against the computer reaches the count")
	if not game.st["counting"]:
		QaStage.to_count(game)
	game.count.count_now(game._count_done)
	expect(game.counted, "the count ends the game")
	expect(game.data["finished"] >= 1, "a counted game is recorded as finished")
	var r: Dictionary = game.data["records"].get("gentle", {})
	expect(int(r.get("played", 0)) >= 1, "the record against Nell is kept")


func test_count_toggle_and_result(game: Node) -> void:
	QaStage.reset(game, 12)
	QaStage.play(game, 20)
	QaStage.to_count(game)
	expect(game.counting_now(), "two passes open the count")
	var s: Dictionary = game.count.summary()
	expect((s["totals"] as Array).size() == 2, "the count has totals for both sides")
	var stone := -1
	for p in R.CELLS:
		if game.st["board"][p] != R.EMPTY:
			stone = p
			break
	var was_dead: bool = stone in game.dead
	game.tap_point(stone)
	expect((stone in game.dead) != was_dead, "a tap on a stone toggles its group")
	game.tap_point(stone)
	expect((stone in game.dead) == was_dead, "a second tap toggles it back")
	var empty := -1
	for p in R.CELLS:
		if game.st["board"][p] == R.EMPTY:
			empty = p
			break
	game.tap_point(empty)
	expect(game.warn == I18n.t("Tap a stone to change its group."), "a tap on an empty point in the count says why")
	game.count.count_now(game._count_done)
	expect(game.counted, "Count ends the game")


func test_drag_and_pass_and_budget(scene: Node) -> void:
	QaStage.reset(scene, 21)
	QaStage.play(scene, 4)
	var first := -1
	var second := -1
	for p in R.legal_moves(scene.st):
		if first < 0:
			first = p
		elif second < 0 and p != first:
			second = p
	var before: int = scene.st["log"].size()
	scene.flow.tap(first)
	expect(scene.ghost == first, "a first tap puts the ghost down")
	scene.flow.drag(second)
	expect(scene.ghost == second and scene.st["log"].size() == before, "a drag moves the ghost and places nothing")
	scene.ghost = -1
	QaStage.enter(scene, "nell_pass")
	expect(scene.tray.sentence.text.contains("passes") and scene.tray.sentence.text.contains("Pass too to count"), "Nell's pass is said plainly: %s" % scene.tray.sentence.text)
	var budget := [Words.refusal("taken"), Words.refusal("breath"), Words.refusal("repeat"), Words.refusal("counting"), Words.refusal("range"),
		Words.ghost_line(R.new_game(0), 40, ""), I18n.t("Takes one stone.") + " " + I18n.t("%d breaths. Tap again to place.") % 3,
		I18n.t("Takes %d stones.") % 4 + " " + I18n.t("%d breath. Tap again to place.") % 1,
		I18n.t("Counted. See the result, or look at the board."), I18n.t("Stones with a cross are taken off. Tap a group to change it."),
		I18n.t("Looking for stones that cannot be saved."), I18n.t("%s passes. Pass too to count, or play on.") % "Nell",
		I18n.t("%s is thinking.") % "Nell", I18n.t("Your turn. Tap a point to place a stone."), I18n.t("Solved. Next, or look at the board."),
		I18n.t("All sixty are solved. Choose one from the shelf."), I18n.t("This game is counted. Play again from the menu."),
		I18n.t("Wait for your turn."), I18n.t("The last move is being shown."), I18n.t("Tap where two lines cross."),
		I18n.t("Tap a stone to change its group."), I18n.t("White steps out here and has %d breaths.") % 10,
		I18n.t("The marked stones are taken before they can be saved."), I18n.t("The marked stones cannot be saved from there."),
		I18n.t("The marked stones stay alive."), I18n.t("Undo takes it back."), I18n.t("No reply here. Undo takes it back."),
		I18n.t("This line is over. Undo takes it back."), I18n.t("Why: this point is the one that works here.")]
	for i in 60:
		budget.append(Words.goal(i))
	for kind in ["take", "save", "press", "pass", "look"]:
		budget.append(Words.hint_kind(kind))
	for line in budget:
		var words: int = String(line).split(" ", false).size()
		expect(words <= 14, "text budget: at most 14 words (%d): %s" % [words, line])

func test_two_players(two: Node) -> void:
	QaStage.reset(two, 13, "steady", true)
	QaStage.play(two, 3)
	expect(two.st["log"].size() >= 2, "two players alternate on one phone")
	expect(two.side_name(0) == "Black" and two.side_name(1) == "White", "two players are named by colour")
	var before_undo: int = two.st["log"].size()
	two.on_undo()
	expect(two.st["log"].size() == before_undo - 1, "undo steps back one move in two-player mode")


## A second copy of the app, as after a restart: it reads the saved data from disk.
func _reopen() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	return scene
