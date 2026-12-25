extends SceneTree
## Every state used for a store picture is reachable, and shows what its caption says.

const Solver = preload("res://scripts/big_solver.gd")
const Milestones = preload("res://scripts/milestones.gd")
const SAVES: Array = ["shikaku_garden_v1.json", "daily.json", "daily_board.json", "big_gardens.json", "milestones.json", "display.json", "settings.json"]

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _open(mode: String) -> Control:
	for file in SAVES:
		if FileAccess.file_exists("user://" + file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	var game: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.qa_mode(mode)
	await process_frame
	return game


func _run() -> void:
	for mode in ["big", "drag", "hint", "flower", "sizes", "large", "journey", "map"]:
		var game: Control = await _open(mode)
		var big = game.big_gardens
		_check(big.visible == (mode not in ["journey", "map"]), mode + " opens the right screen")
		if mode in ["journey", "map"]:
			_check(game.map_overlay.visible == (mode == "map"), mode + " shows the right page")
			_check(game.state["rectangles"].size() > 0, "the journey garden is part finished")
			_check(Milestones.solved_count() == int(game.state["level"]), "badges count the gardens before this one")
		else:
			_check(big.is_solved() == (mode == "flower"), mode + " is finished only in the flower picture")
			for rect in big.rects:
				_check(Solver.check_rect(big.puzzle, rect) == "", mode + " holds only allowed rectangles")
		if mode == "hint":
			_check(big.board.marks.size() > 1 and big.status.text != "", "the hint marks squares and gives a reason")
		if mode == "sizes":
			_check(big.choices.visible, "sizes and levels are shown")
		game.queue_free()
		await process_frame
	print("STORE SHOTS: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures > 0 else 0)
