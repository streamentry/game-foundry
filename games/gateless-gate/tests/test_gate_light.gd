extends SceneTree
## Gate light checks: the wash that spreads from the open gate on a pass. Pure timing
## maths, the animated and reduced-motion paths, resume without animation, and the
## no-flash property (the light only ever rises).

const BoardView = preload("res://scripts/board_view.gd")
const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_timing()
	_check_monotonic()
	_check_animation()
	_check_reduced_motion()
	_check_unsolved_resets()
	_check_resume()
	_check_no_flash()
	print("Gateless Gate gate light: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _all_cells() -> Array:
	var cells: Array = []
	for y in range(RoomData.SIZE):
		for x in range(RoomData.SIZE):
			cells.append(Vector2i(x, y))
	return cells


func _solved_state() -> Dictionary:
	var state: Dictionary = Rules.new_room(0)
	state = Rules.act(state, "down")["state"]
	state = Rules.act(state, "up")["state"]
	state = Rules.act(state, "up")["state"]
	return state


func _board() -> BoardView:
	var board: BoardView = BoardView.new()
	board.size = Vector2(300.0, 300.0)
	root.add_child(board)
	return board


## Check 1: at t=0 nothing is lit; the exit cell reaches full light at LIGHT_RISE.
func _check_timing() -> void:
	var exit_cell := Vector2i(2, 2)
	var all_zero: bool = true
	for cell in _all_cells():
		if BoardView.light_amount(cell, exit_cell, 0.0) != 0.0:
			all_zero = false
	expect(all_zero, "every cell is unlit at t=0")
	expect(BoardView.light_amount(exit_cell, exit_cell, 0.0) == 0.0, "the exit cell is unlit at t=0")
	expect(BoardView.light_amount(exit_cell, exit_cell, BoardView.LIGHT_RISE) == 1.0,
		"the exit cell is fully lit at t=LIGHT_RISE")
	expect(is_equal_approx(BoardView.light_duration(), 8.0 * BoardView.LIGHT_STEP + BoardView.LIGHT_RISE),
		"the light lasts eight rings plus one rise")


## Check 2: for every cell and several exits the light never falls, and every cell ends at 1.0.
func _check_monotonic() -> void:
	var exits: Array = [Vector2i(2, 2), Vector2i(0, 0), Vector2i(4, 4)]
	for exit_cell in exits:
		for cell in _all_cells():
			var previous: float = -1.0
			for i in range(41):
				var amount: float = BoardView.light_amount(cell, exit_cell, float(i) * 0.05)
				expect(amount >= previous, "light for %s from %s never falls" % [cell, exit_cell])
				previous = amount
			expect(BoardView.light_amount(cell, exit_cell, BoardView.light_duration()) == 1.0,
				"light for %s from %s is exactly 1.0 at the end" % [cell, exit_cell])


## Check 3: with motion on, the light starts at the exit and fills every cell by the end.
func _check_animation() -> void:
	var board: BoardView = _board()
	board.set_motion(true)
	var solved: Dictionary = _solved_state()
	expect(Rules.is_solved(solved), "the room 0 script down, up, up passes the room")
	board.set_state(solved)
	board.start_light()
	var dark_at_start: bool = true
	for cell in _all_cells():
		if board.light_level(cell) != 0.0:
			dark_at_start = false
	expect(dark_at_start, "every cell is unlit when the light starts")
	for _i in range(20):
		board._process(0.1)
	var all_lit: bool = true
	for cell in _all_cells():
		if cell in solved["walls"]:
			continue
		if board.light_level(cell) != 1.0:
			all_lit = false
	expect(all_lit, "after the light finishes every non-wall cell is fully lit")
	board.queue_free()


## Check 4: reduced motion shows the final wash at once.
func _check_reduced_motion() -> void:
	var board: BoardView = _board()
	board.set_motion(false)
	board.set_state(_solved_state())
	board.start_light()
	var all_lit: bool = true
	for cell in _all_cells():
		if cell in board.state["walls"]:
			continue
		if board.light_level(cell) != 1.0:
			all_lit = false
	expect(all_lit, "with reduced motion every non-wall cell is lit at once")
	board.queue_free()


## Check 5: a fresh unsolved room has no light, even after a light was running.
func _check_unsolved_resets() -> void:
	var board: BoardView = _board()
	board.set_motion(true)
	board.set_state(_solved_state())
	board.start_light()
	board.set_state(Rules.new_room(0))
	var all_dark: bool = true
	for cell in _all_cells():
		if board.light_level(cell) != 0.0:
			all_dark = false
	expect(all_dark, "an unsolved room resets the light to zero")
	board.queue_free()


## Check 6: a solved state on a fresh board (resume) shows the full light with no animation.
func _check_resume() -> void:
	var board: BoardView = _board()
	board.set_motion(true)
	board.set_state(_solved_state())
	var all_lit: bool = true
	for cell in _all_cells():
		if cell in board.state["walls"]:
			continue
		if board.light_level(cell) != 1.0:
			all_lit = false
	expect(all_lit, "a solved room resumed shows full light without start_light")
	board.queue_free()


## Check 7: each cell's light only ever rises across 0.05 s steps (no flash, no dip).
func _check_no_flash() -> void:
	var board: BoardView = _board()
	board.set_motion(true)
	board.set_state(_solved_state())
	board.start_light()
	var previous: Dictionary = {}
	for cell in _all_cells():
		previous[cell] = 0.0
	var decreases: int = 0
	var steps: int = 0
	while steps < 60:
		board._process(0.05)
		for cell in _all_cells():
			var level: float = board.light_level(cell)
			if level < float(previous[cell]):
				decreases += 1
			previous[cell] = level
		steps += 1
	expect(decreases == 0, "the light never dims on any cell (found %d dips)" % decreases)
	board.queue_free()
