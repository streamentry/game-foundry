extends SceneTree
## First Slop lesson checks: the pure spawn finder (a new Slop in an empty cell is
## found, a real spawn or a slid Slop is not, inputs are never changed), the message
## row and column, the cadence over many seeds, the save flag's validation, and the
## scene: the lesson shows once on the first Slop move, never again, survives undo,
## and a QA session writes no save file.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Lesson = preload("res://scripts/lesson.gd")

const SEEDS: int = 100
const SEED_MOVES: int = 60
const SCENE_SEED: int = 20261129
const FIRST_SLOP_MOVE: int = 3

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	call_deferred("_run")


## Round trip through JSON, the same way a saved file is read back.
func _through_json(raw: Dictionary) -> Dictionary:
	return Rules.normalize(JSON.parse_string(JSON.stringify(raw)))


func _check_pure() -> void:
	# Real tile at cell 0 slides left and stays. A Slop lands in cell 6, empty after the slide.
	var before: Array = Rules.empty_board()
	before[0] = Rules.make_tile("real", 1)
	var after: Array = Rules.empty_board()
	after[0] = Rules.make_tile("real", 1)
	after[6] = Rules.make_tile("slop", 2)
	var before_json: String = JSON.stringify(before)
	var after_json: String = JSON.stringify(after)
	expect(Lesson.spawned_slop_cell(before, "left", after) == 6, "a Slop in an empty cell after the slide is found at 6")
	expect(JSON.stringify(before) == before_json and JSON.stringify(after) == after_json, "spawned_slop_cell never changes its inputs")

	# A real spawn in the same cell is not a Slop.
	var real_spawn: Array = after.duplicate()
	real_spawn[6] = Rules.make_tile("real", 2)
	expect(Lesson.spawned_slop_cell(before, "left", real_spawn) == -1, "a real spawn is not a Slop arrival")

	# A Slop that already sat on the board and slid is not new.
	var slop_before: Array = Rules.empty_board()
	slop_before[2] = Rules.make_tile("slop", 1)
	var slid_only: Array = Rules.slide_board(slop_before, "left")["board"]
	expect(Lesson.spawned_slop_cell(slop_before, "left", slid_only) == -1, "a Slop that only slid is not a new arrival")

	# A tile that moved away leaves its old cell empty; a Slop spawned there is found.
	var moved_from: Array = Rules.empty_board()
	moved_from[3] = Rules.make_tile("real", 1)
	var moved_after: Array = Rules.empty_board()
	moved_after[0] = Rules.make_tile("real", 1)
	moved_after[3] = Rules.make_tile("slop", 1)
	expect(Lesson.spawned_slop_cell(moved_from, "left", moved_after) == 3, "a Slop spawned in the cell a tile just left is found")

	expect(Lesson.message(6).contains("row 2, column 3"), "message(6) names row 2, column 3 (%s)" % Lesson.message(6))
	expect(Lesson.message(0).contains("row 1, column 1"), "message(0) names row 1, column 1")
	expect(Lesson.message(15).contains("row 4, column 4"), "message(15) names row 4, column 4")
	expect(Lesson.message(6).begins_with("A Slop just arrived at row"), "the lesson opens with the arrival sentence")


## Over many games, a Slop spawn on a move with room is found exactly, and no other move is.
func _check_seeds() -> void:
	var slop_spawns: int = 0
	for game_seed in range(1, SEEDS + 1):
		var state: Dictionary = Rules.new_game(game_seed * 7919)
		var cursor: int = 0
		for step in range(SEED_MOVES):
			if bool(state["over"]):
				break
			var dir: String = ""
			var result: Dictionary = {}
			for k in range(Rules.DIRECTIONS.size()):
				var candidate: String = Rules.DIRECTIONS[(cursor + k) % Rules.DIRECTIONS.size()]
				var trial: Dictionary = Rules.apply_move(state, candidate)
				if bool(trial["changed"]):
					dir = candidate
					result = trial
					cursor = (cursor + k + 1) % Rules.DIRECTIONS.size()
					break
			if dir == "":
				break
			var before: Array = state["board"]
			var after: Array = result["state"]["board"]
			var moves: int = int(result["state"]["moves"])
			var room: bool = not Rules.empty_cells(Rules.slide_board(before, dir)["board"]).is_empty()
			var cell: int = Lesson.spawned_slop_cell(before, dir, after)
			if moves % Rules.SLOP_EVERY == 0 and room:
				slop_spawns += 1
				expect(cell >= 0 and after[cell]["kind"] == "slop",
					"seed %d move %d: the Slop spawn is found at a Slop cell (%d)" % [game_seed, moves, cell])
			else:
				expect(cell == -1, "seed %d move %d: no Slop arrival (%d)" % [game_seed, moves, cell])
			state = result["state"]
	expect(slop_spawns > 0, "the seed sweep saw Slop arrivals (%d)" % slop_spawns)


func _check_progress() -> void:
	expect(Progress.fresh_data(5)["slop_taught"] == false, "a fresh save has not shown the Slop lesson")

	var taught: Dictionary = _through_json(Progress.fresh_data(5))
	taught["slop_taught"] = true
	expect(Progress.validated(_through_json(taught), 5)["slop_taught"] == true, "a saved true survives validation")

	var bad_values: Dictionary = {"string": "yes", "number": 1}
	for label in bad_values:
		var raw: Dictionary = _through_json(Progress.fresh_data(5))
		raw["slop_taught"] = bad_values[label]
		expect(Progress.validated(raw, 5)["slop_taught"] == false, "a %s slop_taught loads as false" % label)

	var missing: Dictionary = _through_json(Progress.fresh_data(5))
	missing.erase("slop_taught")
	expect(Progress.validated(missing, 5)["slop_taught"] == false, "a save without slop_taught loads as false")


func _run() -> void:
	_cleanup()
	_check_pure()
	_check_seeds()
	_check_progress()

	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	app.qa_reset(SCENE_SEED)
	app.data["reduce_motion"] = true
	app.data["slop_taught"] = false

	# Changing moves until the first Slop move. Moves 1 and 2 bring no lesson.
	for attempt in range(FIRST_SLOP_MOVE * 4):
		if int(app.state["moves"]) >= FIRST_SLOP_MOVE or bool(app.state["over"]):
			break
		app.qa_play_moves(1)
	expect(int(app.state["moves"]) == FIRST_SLOP_MOVE, "the QA run reaches the first Slop move (%d)" % int(app.state["moves"]))
	expect(bool(app.data["slop_taught"]), "the first Slop move sets slop_taught")
	expect(str(app.status_label.text).begins_with("A Slop just arrived at row"),
		"the first Slop move shows the lesson (%s)" % str(app.status_label.text))

	# The next Slop move (move 6) shows the normal line, not the lesson again.
	app.qa_play_moves(3)
	expect(int(app.state["moves"]) == 2 * FIRST_SLOP_MOVE or bool(app.state["over"]),
		"three more changing moves reach the next Slop move (%d)" % int(app.state["moves"]))
	expect(not str(app.status_label.text).begins_with("A Slop just arrived"),
		"a later Slop shows the normal line, not the lesson (%s)" % str(app.status_label.text))
	expect(bool(app.data["slop_taught"]), "the lesson flag stays set after a later Slop")

	app.undo_move()
	expect(bool(app.data["slop_taught"]), "undo does not reset slop_taught")

	# A QA session never writes the save file.
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "a QA session writes no save file")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Lesson: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
