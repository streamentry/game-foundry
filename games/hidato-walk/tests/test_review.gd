## When the store may be asked to show its rating prompt: after finished boards on three days,
## once a release, and only over a finished board. This game has no sheets or menus.
extends SceneTree

const Bridge = preload("res://scripts/foundry/review_bridge.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")

const GATE := "user://foundry_review_gate.json"
const OWN_GATE := "user://review_test.json"
const MAIN := "res://scenes/main.tscn"

var failures := 0
var checks := 0
var asked := 0


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("review test watchdog")
		quit(1))
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)
		print("FAIL: " + what)


func settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func rest(seconds: float) -> void:
	await create_timer(seconds).timeout


func clear() -> void:
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()
	for p in [Progress.FILE_PATH, Progress.BACKUP_PATH, GATE, OWN_GATE]:
		for path in [p, p + ".tmp"]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func open_scene() -> Node:
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	await settle()
	if not ("review" in scene):
		print("FAIL: the game has no review bridge")
		quit(1)
		return null
	scene.review = Bridge.new(OWN_GATE, func() -> bool:
		asked += 1
		return true)
	scene.review.load_state()
	return scene


func close_scene(scene: Node) -> void:
	scene.queue_free()
	await settle(2)


## The first square the player fills, and its number in the answer.
func open_square(scene: Node) -> int:
	return Rules.blank(scene.level).find(0)


func answer_at(scene: Node, index: int) -> int:
	return int(Factory.reference_solution(int(scene.state["level"]))[index])


## Fills every empty square through the game's own select and keypad.
func solve(scene: Node) -> void:
	var blanks: Array = Rules.blank(scene.level)
	for i in range(blanks.size()):
		if int(blanks[i]) == 0 and int(scene.state["entries"][i]) != answer_at(scene, i):
			scene._select(i)
			scene._enter(answer_at(scene, i))


## Takes one number off a finished board and writes it back.
func rewrite_one(scene: Node) -> void:
	var i := open_square(scene)
	scene._select(i)
	scene._enter(0)
	scene._enter(answer_at(scene, i))


func tap(scene: Node) -> void:
	var event := InputEventMouseButton.new()
	event.pressed = true
	scene._input(event)


func count(scene: Node) -> int:
	return scene.review.completions()


func run() -> void:
	clear()
	var scene: Node = await open_scene()
	if scene == null:
		return
	var today: int = Bridge.local_day_ordinal()
	scene.review.record_completion(1, today - 2)
	scene.review.record_completion(2, today - 1)

	solve(scene)
	check(Rules.complete(scene.level, scene.state["entries"]), "the board is finished")
	check(count(scene) == 3, "one finished board is one more completion (%d)" % count(scene))
	check(not scene._review_rest.is_stopped(), "a finished board starts the pause")
	tap(scene)
	check(scene._review_rest.is_stopped(), "a tap puts the request off")

	# From here the gate is ready to ask; only the screen holds it back.
	scene._undo()
	scene._ask_for_review()
	check(asked == 0, "no request over a board that is still open")
	solve(scene)
	check(count(scene) == 3, "undo and redo of the last number count nothing (%d)" % count(scene))
	rewrite_one(scene)
	check(count(scene) == 3, "rewriting a number on a finished board counts nothing (%d)" % count(scene))
	check(scene._review_rest.is_stopped(), "none of that starts a new pause")

	scene._next()
	scene._ask_for_review()
	check(asked == 0, "no request over the next, empty board")
	scene._previous()
	rewrite_one(scene)
	check(count(scene) == 3, "reopening a finished board counts nothing (%d)" % count(scene))

	# The real pause.
	scene._next()
	solve(scene)
	check(count(scene) == 4, "the next board counts (%d)" % count(scene))
	await rest(3.0)
	check(asked == 1, "one request after a finished board has rested (%d)" % asked)

	scene._restart()
	solve(scene)
	check(count(scene) == 5, "a board solved again from empty counts (%d)" % count(scene))
	scene._ask_for_review()
	check(asked == 1, "never a second request in this version (%d)" % asked)

	# Today's board counts too, once.
	scene._toggle_daily()
	solve(scene)
	check(count(scene) == 6, "today's board counts (%d)" % count(scene))
	scene._undo()
	solve(scene)
	check(count(scene) == 6, "undo and redo on today's board count nothing (%d)" % count(scene))

	# After a restart of the app, a finished board that is opened up again stays counted.
	scene._toggle_daily()
	var i := open_square(scene)
	scene._select(i)
	scene._enter(0)
	await close_scene(scene)
	scene = await open_scene()
	check(not Rules.complete(scene.level, scene.state["entries"]), "the board is one number short after a restart")
	solve(scene)
	check(count(scene) == 6, "a restart does not make that board count twice (%d)" % count(scene))

	await close_scene(scene)
	clear()
	print("hidato review checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
