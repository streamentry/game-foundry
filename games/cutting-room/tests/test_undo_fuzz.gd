extends SceneTree
## Seeded fuzz for Cutting Room undo, replay and save round trips.
## 1,000 sequences of 40 actions: 60% moves, 30% undo, 10% save round trip.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")

const SEQUENCES: int = 1000
const STEPS: int = 40

var checks: int = 0
var failures: int = 0
## Local xorshift stream that chooses actions; reseeded for every sequence.
var rng: int = 1


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Gameplay fields only, so the hash ignores the transient "changed" flag and history.
func state_hash(state: Dictionary) -> String:
	return JSON.stringify([state["board"], state["score"], state["moves"], state["rng"], state["over"]])


func _draw(n: int) -> int:
	var drawn: Array = Rules.draw(rng, n)
	rng = int(drawn[1])
	return int(drawn[0])


func _initialize() -> void:
	for seq in range(SEQUENCES):
		_run_sequence(seq)
	print("test_undo_fuzz: %d checks, %d failures over %d sequences" % [checks, failures, SEQUENCES])
	quit(0 if failures == 0 else 1)


func _run_sequence(seq: int) -> void:
	var state: Dictionary = Rules.new_game(seq + 1)
	var stack: Array = []
	rng = Rules.seed_rng(seq * 7919 + 13)
	for step in range(STEPS):
		var roll: int = _draw(100)
		if roll < 60:
			state = _move(state, stack)
		elif roll < 90:
			state = _undo(state, stack)
		else:
			state = _save_round_trip(state)
		expect((state["history"] as Array).size() == stack.size(), "history size matches undo stack")


func _move(state: Dictionary, stack: Array) -> Dictionary:
	var direction: String = str(Rules.DIRECTIONS[_draw(Rules.DIRECTIONS.size())])
	var before: String = state_hash(state)
	var next: Dictionary = Rules.apply_move(state, direction)
	if not bool(next["changed"]):
		expect(state_hash(next) == before, "unchanged move keeps hash")
		return state
	stack.append({"before": before, "after": state_hash(next), "dir": direction})
	return next


func _undo(state: Dictionary, stack: Array) -> Dictionary:
	if stack.is_empty():
		expect(not bool(Rules.undo(state)["changed"]), "undo with no history changes nothing")
		return state
	var entry: Dictionary = stack.pop_back()
	var restored: Dictionary = Rules.undo(state)
	expect(state_hash(restored) == str(entry["before"]), "undo restores exact hash")
	# Replay the undone move a third of the time: the restored RNG must spawn the same tile.
	if _draw(3) == 0:
		var again: Dictionary = Rules.apply_move(restored, str(entry["dir"]))
		expect(bool(again["changed"]), "replayed undone move changes the board")
		expect(state_hash(again) == str(entry["after"]), "replay after undo reproduces the spawn")
		if bool(again["changed"]):
			stack.append(entry)
			return again
	return restored


func _save_round_trip(state: Dictionary) -> Dictionary:
	var data: Dictionary = Progress.fresh(1)
	data["game"] = state
	var raw: Variant = JSON.parse_string(JSON.stringify(data))
	var loaded: Dictionary = Progress.validated(raw, 999)
	var game: Dictionary = loaded["game"]
	expect(state_hash(game) == state_hash(state), "save round trip keeps the state hash")
	expect((game["history"] as Array).size() == (state["history"] as Array).size(),
		"save round trip keeps the history length")
	return game
