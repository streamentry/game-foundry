extends SceneTree
## Suggest a move: the hint is pure, always names a slide that changes the
## board, avoids a Patrol bust when a safe slide exists, and the Hint button
## outlines its arrow until the board changes.
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Builds a 16-cell board from four rows.
func grid(rows: Array) -> Array:
	var out: Array = []
	for row in rows:
		out.append_array(row)
	return out


func _initialize() -> void:
	Progress.delete_saved()
	test_game_over_gives_no_hint()
	test_hint_is_pure_and_changes_board()
	test_hint_is_deterministic()
	test_hint_avoids_patrol_bust()
	call_deferred("_run")


func test_game_over_gives_no_hint() -> void:
	var s: Dictionary = Rules.new_game(5, {})
	s["cells"] = grid([[1, 2, 1, 2], [2, 1, 2, 1], [1, 2, 1, 2], [2, 1, 2, 1]])
	s["over"] = true
	var hint: Dictionary = Rules.suggest_move(s)
	expect(str(hint["dir"]) == "" and str(hint["reason"]) == "", "a game over state gets no hint")
	s["over"] = false
	hint = Rules.suggest_move(s)
	expect(str(hint["dir"]) == "" and str(hint["reason"]) == "", "a board no slide can change gets no hint")


func test_hint_is_pure_and_changes_board() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var checked: int = 0
	for seed_value in range(1, 201):
		var s: Dictionary = Rules.new_game(seed_value * 7919, {})
		rng.seed = seed_value
		for step in range(40):
			if bool(s["over"]):
				break
			var before: Dictionary = s.duplicate(true)
			var hint: Dictionary = Rules.suggest_move(s)
			expect(Rules.same(before, s), "suggest_move does not change its input (seed %d step %d)" % [seed_value, step])
			var dir: String = str(hint["dir"])
			expect(dir != "", "a live run gets a hint (seed %d step %d)" % [seed_value, step])
			if dir == "":
				break
			checked += 1
			expect(Rules.changed(s, Rules.apply_move(s, {"dir": dir})),
				"the hinted %s changes the board (seed %d step %d)" % [dir, seed_value, step])
			var reason: String = str(hint["reason"])
			expect(reason != "" and reason.length() <= 60, "the reason is present and at most 60 characters (%s)" % reason)
			# Alternate between the hint and a random direction so runs vary.
			var pick: String = dir
			if step % 2 == 1:
				pick = str(Rules.DIRS[rng.randi() % Rules.DIRS.size()])
			s = Rules.apply_move(s, {"dir": pick})
	expect(checked >= 200, "the hint was checked on at least 200 positions (%d)" % checked)


func test_hint_is_deterministic() -> void:
	var s: Dictionary = Rules.new_game(2026, {})
	for step in range(10):
		var first: Dictionary = Rules.suggest_move(s)
		expect(Rules.same(first, Rules.suggest_move(s)), "the same state gives the same hint (step %d)" % step)
		if bool(s["over"]):
			break
		s = Rules.apply_move(s, {"dir": str(first["dir"])})


## Patrol at the left edge of row 1, a tier 3 job beside it. A left swipe
## slides the job out of the way and the Patrol steps into the job. Up, down
## and right bust nothing, and they tie, so DIRS order picks up.
func test_hint_avoids_patrol_bust() -> void:
	var cells: Array = grid([[20, 3, 0, 0], [0, 0, 0, 1], [0, 0, 0, 0], [0, 0, 0, 0]])
	var s: Dictionary = Rules.new_game(1, {})
	s["cells"] = cells
	s["heat"] = 0
	s["quiet"] = 0
	s["over"] = false
	s["history"] = []
	s["moves"] = 0
	s["score"] = 0
	var left_slide: Dictionary = Rules.slide_board(cells, "left")
	var left_patrol: Dictionary = Rules.patrol_step(left_slide["cells"], "left")
	expect(int(left_patrol["busts"]) == 1, "sanity: a left swipe busts the job")
	var hint: Dictionary = Rules.suggest_move(s)
	expect(str(hint["dir"]) != "left", "the hint avoids the Patrol bust, got %s" % str(hint["dir"]))
	expect(str(hint["dir"]) == "up", "ties keep the DIRS order, got %s" % str(hint["dir"]))
	var chosen_slide: Dictionary = Rules.slide_board(cells, str(hint["dir"]))
	var chosen_patrol: Dictionary = Rules.patrol_step(chosen_slide["cells"], str(hint["dir"]))
	expect(int(chosen_patrol["busts"]) == 0, "the hinted slide busts no job")


func _run() -> void:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.qa_reset(20261129)
	var before: String = JSON.stringify(app.game)
	var dir: String = app.show_hint()
	expect(dir != "", "the Hint button finds a move on the QA board")
	expect(JSON.stringify(app.game) == before, "show_hint leaves the run unchanged")
	var reason: String = str(Rules.suggest_move(app.game)["reason"])
	expect(app.status_label.text == reason, "the status line shows the hint reason, got \"%s\"" % app.status_label.text)
	expect(app.hint_button.accessibility_name == "Suggest a move", "the Hint button has its accessible name")
	expect(app.hint_button.custom_minimum_size.y >= 48.0, "the Hint button is at least 48 px tall")
	expect(app.hinted_dir == dir, "the hinted direction is remembered")
	var outlined: StyleBoxFlat = app.pad[dir].get_theme_stylebox("normal") as StyleBoxFlat
	expect(outlined.border_color == Catalog.BRASS and outlined.border_width_left == 3, "the suggested arrow has a brass outline")
	app.hint_button.emit_signal("pressed")
	expect(app.hinted_dir == dir, "pressing the Hint button suggests the same move again")
	expect(app.apply_direction(dir), "the hinted move is a legal move")
	expect(app.hinted_dir == "", "a move clears the hint")
	var plain: StyleBoxFlat = app.pad[dir].get_theme_stylebox("normal") as StyleBoxFlat
	expect(plain.border_width_left == 1, "the arrow outline is removed after a move")
	app.queue_free()
	await process_frame
	Progress.delete_saved()
	finish()


func finish() -> void:
	print("Hint: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
