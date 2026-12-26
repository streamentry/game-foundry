extends SceneTree
## The ladder on the phone screen (414x896, 414x815 with a notch and home bar, 504x896, 672x896) on ladders
## 1, 61, 101, 128, 181 and 200: the goal board sits above every free rung, the free rungs above the current
## word, the planks below it; all of it is inside the ladder; the tiles and the Climb, Undo and Hint buttons
## fit the screen and are at least 44 pt on both sides. A win shows the way on and the evening, Undo or Start
## again brings the day back, focus moves to the way on, and the last ladder leads to Today's board and back.
## A ladder whose rungs are all used without the goal says so, and Hint then says how far to undo.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Words = preload("res://scripts/words.gd")
const Hints = preload("res://scripts/hints.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const SIZES := [Vector2i(414, 896), Vector2i(414, 815), Vector2i(504, 896), Vector2i(672, 896)]
const LADDERS := [0, 60, 100, 127, 180, 199]
const MIN_PT := 44.0
const NO_RUNGS := "No rungs left. Undo a step, or tap Hint."

var checks := 0
var failures := 0
var _budget := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var watchdog := create_timer(55.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: ladder screen watchdog, the test did not finish")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()


func _solve(app) -> void:
	for word in Factory.reference_solution(int(app.state["level"])):
		app.qa_climb(word)


func _inside(rect: Rect2, outer: Rect2) -> bool:
	return outer.grow(1.0).encloses(rect)


## Geometry of the ladder at its current state, in screen pixels.
func _layout_checks(app, screen: Rect2, label: String) -> void:
	var ladder = app.ladder
	var box: Rect2 = ladder.get_global_rect()
	var goal: Rect2 = ladder.goal_board.get_global_rect()
	var current: Rect2 = ladder.current_row.get_global_rect()
	var planks: Array = []
	for plank in ladder.planks:
		planks.append(plank.get_global_rect())
	var rungs: Array = []
	for y in ladder._bars:
		rungs.append(box.position.y + float(y))
	expect(rungs.size() == int(app.level["limit"]) - app.state["path"].size(), "%s: one bare rung for each free step" % label)
	for y in rungs:
		expect(goal.end.y <= y + 0.5, "%s: the goal board is above every free rung" % label)
		expect(y < current.position.y, "%s: every free rung is above the current word" % label)
	for rect in planks:
		expect(rect.position.y >= current.end.y - 0.5, "%s: every plank is below the current word" % label)
	expect(not goal.intersects(current), "%s: the goal board and the current word do not overlap" % label)
	for rect in planks:
		expect(not rect.intersects(current) and not rect.intersects(goal) and _inside(rect, box), "%s: each plank is clear of the others and inside the ladder" % label)
	expect(_inside(goal, box) and _inside(current, box), "%s: the goal board and the current word are inside the ladder" % label)
	for y in rungs:
		expect(y >= box.position.y and y <= box.end.y, "%s: every free rung is inside the ladder" % label)
	for tile in ladder.tiles:
		var r: Rect2 = tile.get_global_rect()
		expect(screen.grow(0.5).encloses(r), "%s: the letter tiles are on the screen" % label)
		expect(r.size.x >= MIN_PT and r.size.y >= MIN_PT, "%s: a letter tile is at least 44 pt" % label)
	for button in [app.climb_button, app.undo_button, app.hint_button]:
		var r: Rect2 = button.get_global_rect()
		expect(screen.grow(0.5).encloses(r), "%s: %s is on the screen" % [label, button.accessibility_name])
		expect(r.size.x >= MIN_PT and r.size.y >= MIN_PT, "%s: %s is at least 44 pt on both sides" % [label, button.accessibility_name])


## A path of exactly `limit` real steps that never reaches the goal, or [] if the search gives up.
func _wall(level: Dictionary, path: Array) -> Array:
	if path.size() == int(level["limit"]):
		return path
	_budget += 1
	if _budget > 50000:
		return []
	for word in Words.neighbours(Rules.current(level, path)):
		if word != level["goal"] and Rules.check_step(level, path, word) == "":
			var found := _wall(level, path + [word])
			if not found.is_empty():
				return found
	return []

func _run() -> void:
	_clean()
	var heading_end := 0.0
	for size in SIZES:
		root.size = size
		root.content_scale_size = size
		var app = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		app._set_reduced_motion(true, false)
		var screen: Rect2 = app.get_viewport().get_visible_rect()
		for index in LADDERS:
			Progress.set_level(app.state, index)
			app.state["unlocked"] = Factory.COUNT
			app._load_level()
			for i in 4:
				await process_frame
			var label := "%dx%d ladder %d" % [size.x, size.y, index + 1]
			heading_end = app.heading.get_global_rect().end.y
			expect(absf(app.lane.global_position.y + app.lane.hill_top() - heading_end) < 1.0, "%s: the tree and hill start under the title" % label)
			_layout_checks(app, screen, label)
			_solve(app)
			for i in 3:
				await process_frame
			expect(app.solved_box.visible and app.lane.evening, "%s: a win shows the way on and the evening" % label)
			# Known bug (not fixed here): 414x815 after a restored solved save, see the report. main.gd:226-238 (_refresh) keeps the old
			# climb text on an unsolved ladder, and the solved box then grows to about 1966 px tall.
			expect(screen.grow(0.5).encloses(app.onward_button.get_global_rect()), "%s: the way on is on the screen" % label)
			expect(app.onward_button.has_focus(), "%s: focus moves to the way on after a win" % label)
			app.undo_button.pressed.emit()
			await process_frame
			expect(not app.solved_box.visible and not app.lane.evening and app.wheel.visible, "%s: Undo brings the cards and the day back" % label)
			app.sheets.restart_button.pressed.emit()
			await process_frame
			expect(app.state["path"].is_empty() and not app.lane.evening, "%s: Start again clears the climb" % label)
		if size == SIZES[0]:
			await _special(app, screen)
		app.queue_free()
		await process_frame
	_clean()
	print("ladder screen checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _special(app, screen: Rect2) -> void:
	# Focus: a move keeps it on a letter tile, and Hint keeps it on Hint while it reveals a step.
	Progress.set_level(app.state, 60)
	app._load_level()
	app.ladder.tiles[0].grab_focus()
	app.qa_climb(Factory.reference_solution(60)[0])
	var owner = root.gui_get_focus_owner()
	expect(owner != null and app.ladder.tiles.has(owner) and not owner.disabled, "focus stays on a letter tile after a move")
	app.hint_button.grab_focus()
	app.hint_button.pressed.emit()
	app.hint_button.pressed.emit()
	expect(app.hint_button.has_focus(), "a step filled in by Hint leaves focus on Hint")

	# The last ladder leads to Today's board, and Today's board leads back.
	Progress.set_level(app.state, Factory.COUNT - 1)
	app._load_level()
	_solve(app)
	expect(app.onward_button.text == "Today's board", "the last ladder leads to Today's board (got %s)" % app.onward_button.text)
	app._won_at = -app.DOUBLE_TAP_MS   # as if the player had looked at the result first
	app.onward_button.pressed.emit()
	expect(app._in_daily(), "Today's board opens from the last ladder")
	_solve(app)
	expect(app.onward_button.text == "Back to my boards", "Today's board leads back to the journey")
	app._won_at = -app.DOUBLE_TAP_MS   # as if the player had looked at the result first
	app.onward_button.pressed.emit()
	expect(not app._in_daily(), "back on the journey")

	# Every rung used, no goal: say so, and Hint says how many steps to undo; undoing them makes it solvable.
	Progress.set_level(app.state, 103)
	app._load_level()
	var wall: Array = _wall(app.level, [])
	expect(wall.size() == int(app.level["limit"]), "a climb that uses every rung and misses the goal exists")
	for word in wall:
		app.qa_climb(word)
	expect(not Rules.complete(app.level, app.state["path"]) and app.status_label.text == NO_RUNGS,
		"a full ladder that misses the goal says what to do (got %s)" % app.status_label.text)
	var hint: Dictionary = Hints.next_hint(app.level, app.state["path"])
	app.hint_button.pressed.emit()
	var steps := int(hint["undo"]) if hint["kind"] == "back" else -1
	var want := "%s is out of reach from here. Undo %d %s." % [app.level["goal"], steps, "step" if steps == 1 else "steps"]
	expect(steps >= 1 and app.status_label.text == want, "Hint says how many steps to undo (got %s)" % app.status_label.text)
	for i in steps:
		app.undo_button.pressed.emit()
	expect(app.status_label.text != NO_RUNGS and Hints.next_hint(app.level, app.state["path"])["kind"] == "step",
		"after the undo the ladder can be climbed again")
	var guard := 0
	while not Rules.complete(app.level, app.state["path"]) and guard < 20:
		app.qa_climb(Hints.next_hint(app.level, app.state["path"])["word"])
		guard += 1
	expect(Rules.complete(app.level, app.state["path"]), "the ladder is solved after the undo")
	expect(screen.grow(0.5).encloses(app.onward_button.get_global_rect()), "the way on is on the first screen after the win")
