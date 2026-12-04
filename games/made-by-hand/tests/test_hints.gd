extends SceneTree
## Hint checks: the suggestion reads only the board. It names a changing direction,
## avoids Bait while a clean direction exists, never mutates its input, is
## deterministic, and the Hint button shows its reason without changing play.
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")

const SWEEP_SEEDS: int = 200
const CHECK_MOVES: int = 80
const MEASURE_CAP: int = 400

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


## Codes: r1..r7 real, s1..s3 slop, b2 bait, x2 bloat, "." empty. Four rows of codes.
func board_from(rows: Array) -> Array:
	var board: Array = []
	var kinds: Dictionary = {"r": "real", "s": "slop", "b": "bait", "x": "bloat"}
	for row in rows:
		for code in str(row).split(" ", false):
			if code == ".":
				board.append(null)
			else:
				board.append(Rules.make_tile(kinds[code.substr(0, 1)], int(code.substr(1))))
	return board


func state_with(board: Array) -> Dictionary:
	var state: Dictionary = Rules.new_game(1)
	state["board"] = board
	state["over"] = not Rules.has_legal_move(board)
	return state


func has_bait(events: Array) -> bool:
	for event in events:
		if event["type"] == "bait":
			return true
	return false


func _run() -> void:
	# A row of two Sketches merges when swiped left; left comes first in the tie.
	var merge_state: Dictionary = state_with(board_from([
		"r1 . r1 .", ". . . .", ". . . .", ". . . .",
	]))
	var merge_hint: Dictionary = Hints.suggest(merge_state)
	expect(merge_hint.get("dir", "") == "left", "two Sketches in a row: the hint picks left (%s)" % str(merge_hint.get("dir", "")))
	expect(str(merge_hint.get("reason", "")).contains("merge"), "the merge hint's reason mentions a merge")

	# A Sketch next to a Slop of the same tier makes Bait when swiped left or right.
	# Up is clean, so the hint must not name left or right.
	var bait_state: Dictionary = state_with(board_from([
		"r1 s1 . .", ". . . .", "r2 . . .", ". . . .",
	]))
	var bait_hint: Dictionary = Hints.suggest(bait_state)
	var bait_dir: String = str(bait_hint.get("dir", ""))
	expect(bait_dir != "", "a board with a clean move gets a hint")
	expect(bait_dir != "left" and bait_dir != "right", "the hint avoids a direction that makes Bait (%s)" % bait_dir)
	expect(not has_bait(Rules.slide_board(bait_state["board"], bait_dir)["events"]), "the hinted direction makes no Bait")

	# A game-over state gets no hint.
	var over_state: Dictionary = merge_state.duplicate(true)
	over_state["over"] = true
	expect(Hints.suggest(over_state).is_empty(), "suggest returns {} when the game is over")

	# Sweep: 200 seeds, 80 moves each, following the hint.
	var determinism_ok: bool = true
	for seed in range(1, SWEEP_SEEDS + 1):
		var state: Dictionary = Rules.new_game(seed)
		var moves: int = 0
		while moves < CHECK_MOVES and not bool(state["over"]):
			var before: String = JSON.stringify(state)
			var hint: Dictionary = Hints.suggest(state)
			expect(JSON.stringify(state) == before, "seed %d move %d: suggest does not change its input" % [seed, moves])
			if hint.is_empty():
				expect(false, "seed %d move %d: a live board gets a hint" % [seed, moves])
				break
			var dir: String = str(hint["dir"])
			var slid: Dictionary = Rules.slide_board(state["board"], dir)
			expect(not Rules.same_board(slid["board"], state["board"]), "seed %d move %d: the hinted move changes the board" % [seed, moves])
			var clean_exists: bool = false
			for other in Rules.DIRECTIONS:
				var trial: Dictionary = Rules.slide_board(state["board"], other)
				if not Rules.same_board(trial["board"], state["board"]) and not has_bait(trial["events"]):
					clean_exists = true
			if clean_exists:
				expect(not has_bait(slid["events"]), "seed %d move %d: the hint avoids Bait when a clean move exists" % [seed, moves])
			if JSON.stringify(Hints.suggest(state)) != JSON.stringify(hint):
				determinism_ok = false
			state = Rules.apply_move(state, dir)["state"]
			moves += 1
	expect(determinism_ok, "suggest gives the same result when called twice")

	# Measurement only: moves to game over when following the hint, capped at 400.
	var lengths: Array = []
	for seed in range(1, SWEEP_SEEDS + 1):
		var state: Dictionary = Rules.new_game(seed)
		var moves: int = 0
		while moves < MEASURE_CAP and not bool(state["over"]):
			var hint: Dictionary = Hints.suggest(state)
			if hint.is_empty():
				break
			state = Rules.apply_move(state, str(hint["dir"]))["state"]
			moves += 1
		lengths.append(moves)
	lengths.sort()
	var median: int = int(lengths[lengths.size() / 2])
	print("hint policy median moves = %d" % median)

	# Scene: the Hint button is visible, large and named; pressing it only explains.
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	app.qa_reset(20261129)
	await process_frame
	await process_frame
	var button: Button = app.hint_button
	expect(button != null, "the Hint button exists")
	if button != null:
		expect(button.is_visible_in_tree(), "the Hint button is visible")
		expect(button.size.y >= 48.0, "the Hint button is at least 48 px tall (%f)" % button.size.y)
		expect(str(button.accessibility_name) != "", "the Hint button has an accessible name")
	var score_before: int = int(app.state["score"])
	var moves_before: int = int(app.state["moves"])
	var history_before: int = (app.state["history"] as Array).size()
	var board_before: String = JSON.stringify(app.state["board"])
	app.show_hint()
	expect(str(app.status_label.text).begins_with("Try "), "pressing Hint shows a Try line (%s)" % str(app.status_label.text))
	expect(int(app.state["score"]) == score_before, "Hint leaves the score unchanged")
	expect(int(app.state["moves"]) == moves_before, "Hint leaves the move count unchanged")
	expect((app.state["history"] as Array).size() == history_before, "Hint leaves the undo history unchanged")
	expect(JSON.stringify(app.state["board"]) == board_before, "Hint leaves the board unchanged")

	app.queue_free()
	await process_frame
	print("Hints: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
