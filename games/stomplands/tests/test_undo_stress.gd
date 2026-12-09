extends SceneTree
## Pure-rules undo stress (G4): long random-direction play with undo, then full unwind.
## Prints "UndoStress: N checks, M failures".
const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const SEEDS: int = 5
const CYCLES: int = 1000
const DETERMINISM_EVERY: int = 100
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func strip(st: Dictionary) -> Dictionary:
	var copy: Dictionary = st.duplicate(true)
	copy.erase("changed")
	return copy


func valid_cells(st: Dictionary) -> bool:
	for v in st["cells"]:
		if int(v) < 0 or int(v) > 6:
			return false
	return true


func _initialize() -> void:
	for seed_value in range(1, SEEDS + 1):
		_run_seed(seed_value)
	print("UndoStress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _run_seed(seed_value: int) -> void:
	var start: Dictionary = Rules.new_game(seed_value)
	var state: Dictionary = start
	var history: Array = []
	var changes: int = 0
	var invalid: int = 0
	for i in range(CYCLES):
		var dir: String = Codes.DIRS[i % Codes.DIRS.size()]
		if i % DETERMINISM_EVERY == 0:
			var again: Dictionary = Rules.apply_move(state.duplicate(true), dir)
			expect(strip(Rules.apply_move(state, dir)) == strip(again),
				"seed %d cycle %d: the same move from the same state is identical" % [seed_value, i])
		var next: Dictionary = Rules.apply_move(state, dir)
		if bool(next["changed"]):
			history.append(state)
			state = next
			changes += 1
		if i % 3 == 2 and not history.is_empty():
			state = history.pop_back()
		if not valid_cells(state):
			invalid += 1
	expect(changes > 0, "seed %d: the random play changed the board" % seed_value)
	expect(invalid == 0, "seed %d: every cell stays in 0..6 (%d invalid states)" % [seed_value, invalid])
	while not history.is_empty():
		state = history.pop_back()
	expect(JSON.stringify(strip(state)) == JSON.stringify(strip(start)),
		"seed %d: unwinding the whole history returns to the starting board" % seed_value)
