extends SceneTree
## All sixty small positions solved on the real screen with the hint, and a wrong move answered on
## the board, explained in one sentence, and taken back by Undo. Prints checks=N failures=M.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(600.0)
	watchdog.timeout.connect(func() -> void:
		push_error("position test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 6:
		await process_frame
	scene.instant = true
	expect(Problems.count() == 60, "the list holds sixty positions")
	var solved := 0
	for i in Problems.count():
		if _solve(scene, i):
			solved += 1
	expect(solved == Problems.count(), "every position is solved through the screen with its hint (%d of %d)" % [solved, Problems.count()])
	_wrong_move(scene)
	_nell(scene)
	scene.queue_free()
	Save.write(Save.defaults())
	print("position checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Solves position i by the hint, tapping as a person does (a tap, then a second tap).
func _solve(scene: Node, i: int) -> bool:
	scene.pos_play.open(i)
	var moves := 0
	while Problems.status(i, scene.st) == "play" and moves < 8:
		scene.on_mid()
		var p: int = Problems.hint(i, scene.st)
		if p < 0:
			break
		if scene.hint_point != p:
			expect(false, "the hint button shows the hint's point in position %d" % i)
			return false
		scene.tap_point(p)
		scene.tap_point(p)
		moves += 1
	var ok: bool = Problems.status(i, scene.st) == "solved" and bool(scene.position_solved)
	expect(ok, "position %d is solved on the screen" % i)
	return ok


func _nell(scene: Node) -> void:
	scene.pos_play.open(0)
	expect(scene.nell_btn.visible, "Play Nell is offered once three first steps are solved")
	scene.play_nell()
	expect(scene.data["mode"] == "game" and scene.data["level"] == "gentle" and scene.st["log"].is_empty(), "Play Nell starts a game against Nell")

func _wrong_move(scene: Node) -> void:
	scene.pos_play.open(0)
	var wrong := -1
	for p in R.legal_moves(scene.st):
		if not Problems.works(0, scene.st, p):
			wrong = p
			break
	expect(wrong >= 0, "position 0 has a wrong move to try")
	scene.tap_point(wrong)
	scene.tap_point(wrong)
	expect(Problems.status(0, scene.st) == "failed", "the wrong move ends the line")
	expect(scene.st["log"].size() == 2, "the wrong move and its reply are on the board")
	expect(scene.note != "" and not scene.note.to_lower().contains("wrong"), "one factual sentence says why, without the word wrong")
	scene.on_undo()
	expect(scene.st["log"].is_empty() and Problems.status(0, scene.st) == "play", "Undo takes the wrong move and the reply back")
