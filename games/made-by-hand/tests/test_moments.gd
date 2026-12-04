extends SceneTree
## Merge moment checks: a tier that first appears on the board is found, framed
## and announced, the frame clears on the next move or undo, merged tiles pop
## harder, and reduce motion stops all scaling.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Moments = preload("res://scripts/moments.gd")

const PROPERTY_SEEDS: int = 100
const PROPERTY_MOVES: int = 60
const SCENE_SEED: int = 20261129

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


## A board with the given real tiles, as {cell: tier}.
func _real_board(tiers: Dictionary) -> Array:
	var board: Array = Rules.empty_board()
	for cell in tiers:
		board[int(cell)] = Rules.make_tile("real", int(tiers[cell]))
	return board


func _check_pure() -> void:
	var mixed: Array = Rules.empty_board()
	mixed[0] = Rules.make_tile("slop", 3)
	mixed[1] = Rules.make_tile("bait", 3)
	mixed[2] = Rules.make_tile("bloat", 3)
	mixed[3] = Rules.make_tile("real", 1)
	expect(Moments.max_real_tier(mixed) == 1, "max_real_tier ignores slop, bait and bloat")
	expect(Moments.max_real_tier(Rules.empty_board()) == 0, "max_real_tier is 0 on an empty board")

	var empty: Array = Rules.empty_board()
	expect(Moments.new_top_tier(empty, _real_board({0: 1})) == 0, "a first Sketch is not a moment")
	expect(Moments.new_top_tier(_real_board({0: 2}), _real_board({0: 2, 5: 1})) == 0, "nothing rises: no moment")
	expect(Moments.new_top_tier(_real_board({0: 3}), _real_board({0: 3, 1: 2})) == 0, "a lower tier is not a moment")
	expect(Moments.new_top_tier(_real_board({0: 2}), _real_board({0: 3})) == 3, "a merge to tier 3 is the first Mixtape")
	expect(Moments.new_top_tier(_real_board({0: 3}), _real_board({0: 4})) == 4, "a tier that rises again is a moment")

	var events: Array = [
		{"type": "merge", "cell": 9}, {"type": "bait", "cell": 1},
		{"type": "merge", "cell": 4}, {"type": "merge", "cell": 9},
	]
	expect(Moments.merge_cells(events) == [4, 9], "merge_cells sorts and dedups merge cells only")
	expect(Moments.merge_cells([]).is_empty(), "merge_cells is empty with no events")

	var after: Array = _real_board({6: 3, 10: 3})
	expect(Moments.frame_cell(after, [{"type": "merge", "cell": 2}, {"type": "merge", "cell": 6}], 3) == 6,
		"frame_cell picks the merge cell holding the tier")
	expect(Moments.frame_cell(after, [], 3) == -1, "a new tier with no merge (a spawned Zine) gets no frame")
	expect(Moments.frame_cell(after, [{"type": "merge", "cell": 10}], 2) == -1, "frame_cell is -1 when no tile has the tier")
	expect(Moments.first_line(3) == "First Mixtape on this board.", "first_line names the tier")


## Over many random games, every new tier gets a frame on a real tile of that tier.
func _check_property() -> void:
	var moments: int = 0
	var broken: int = 0
	for game_seed in range(1, PROPERTY_SEEDS + 1):
		var state: Dictionary = Rules.new_game(game_seed * 7919)
		for step in range(PROPERTY_MOVES):
			if bool(state["over"]):
				break
			var result: Dictionary = {}
			for k in range(Rules.DIRECTIONS.size()):
				result = Rules.apply_move(state, Rules.DIRECTIONS[(step + k) % Rules.DIRECTIONS.size()])
				if bool(result["changed"]):
					break
			if not bool(result["changed"]):
				break
			var after: Array = result["state"]["board"]
			var tier: int = Moments.new_top_tier(state["board"], after)
			if tier > 0:
				moments += 1
				var cell: int = Moments.frame_cell(after, result["events"], tier)
				if cell >= 0 and not Rules.same_tile(after[cell], Rules.make_tile("real", tier)):
					broken += 1
				if cell < 0 and not Moments.merge_cells(result["events"]).is_empty() and Moments.max_real_tier(after) > 2:
					broken += 1
			state = result["state"]
	expect(moments > 0, "the random games reach at least one new tier (%d)" % moments)
	expect(broken == 0, "every new tier has a framed real tile of that tier (%d broken of %d)" % [broken, moments])


## Puts two tier 2 tiles in row 0 of a fresh game, with nothing else on the board.
func _set_merge_board(app: Node) -> void:
	var board: Array = Rules.empty_board()
	board[0] = Rules.make_tile("real", 2)
	board[1] = Rules.make_tile("real", 2)
	var state: Dictionary = Rules.new_game(SCENE_SEED)
	state["board"] = board
	state["history"] = []
	state["over"] = false
	app.state = state
	app.refresh()


func _all_at_rest(app: Node) -> bool:
	for cell in app.cells:
		if cell.scale != Vector2.ONE:
			return false
	return true


func _run() -> void:
	_cleanup()
	_check_pure()
	_check_property()

	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	app.qa_reset(SCENE_SEED)
	app.data["reduce_motion"] = false

	# A new tier for the device replaces the first-on-board line with the gallery entry
	# (see test_gallery.gd). This check is about the board frame, so the device already
	# has a Mixtape here.
	app.data["gallery_tier"] = 3
	_set_merge_board(app)
	expect(app.move("left"), "the merge board moves left")
	expect(app.framed_cell == 0, "the merged Mixtape cell is framed (%d)" % app.framed_cell)
	expect(app.status_label.text.begins_with("First Mixtape on this board."),
		"the status line opens with the first Mixtape (%s)" % app.status_label.text)
	expect(app.cells[0].accessibility_name.ends_with(", new on this board"),
		"the framed cell is named as new (%s)" % app.cells[0].accessibility_name)
	expect(app.cells[1].accessibility_name.ends_with(", new on this board") == false,
		"no other cell is named as new")
	expect(app.cells[0].scale.x < 0.9, "a merged tile starts its pulse below 0.9 (%f)" % app.cells[0].scale.x)
	await create_timer(0.4).timeout
	expect(_all_at_rest(app), "every cell is back at scale 1 after the merge pulse")

	app.undo_move()
	expect(app.framed_cell == -1, "undo clears the frame")
	expect(app.cells[0].accessibility_name.ends_with(", new on this board") == false, "undo removes the new name")
	await create_timer(0.4).timeout

	app.data["reduce_motion"] = true
	_set_merge_board(app)
	expect(app.move("left"), "the merge board moves left under reduce motion")
	expect(app.framed_cell == 0, "reduce motion still shows the frame")
	expect(app.cells[0].scale == Vector2.ONE, "reduce motion leaves the merged tile at scale 1")
	expect(_all_at_rest(app), "reduce motion leaves every cell at scale 1")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Moments: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
