extends SceneTree
## Undo planning: refuses what cannot be undone, drops only the last accepted
## press and what followed it, keeps pace changes, and never touches the input log.

const RunLog = preload("res://scripts/run_log.gd")
const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")

const FUZZ_SEED: int = 20261202
const FUZZ_ROUNDS: int = 1000
const FUZZ_VERBS: Array = ["up", "down", "left", "right", "sit", "put_down",
	"open_chest", "close_chest", "wait"]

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
	_check_nothing_to_undo()
	_check_undo_accepted_press()
	_check_refused_press_removed()
	_check_hint_blocks_undo()
	_check_solved_refused()
	_check_fuzz()
	_check_input_unchanged()
	print("Gateless Gate undo: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _accepted_count(room: int, gentle: bool, log: Array) -> int:
	var accepted: Array = []
	RunLog.replay_with_outcomes(room, gentle, log, accepted)
	var count: int = 0
	for index in range(log.size()):
		if _kind(log[index]) == "act" and bool(accepted[index]):
			count += 1
	return count


func _kind(entry: Variant) -> String:
	var parts: Array = entry
	return str(parts[0])


func _check_nothing_to_undo() -> void:
	var empty: Dictionary = RunLog.undo_plan(0, false, [])
	expect(not bool(empty["ok"]) and str(empty["reason"]).contains("nothing to undo"),
		"an empty log has nothing to undo")
	var pace_only: Dictionary = RunLog.undo_plan(0, false, [["pace", false]])
	expect(not bool(pace_only["ok"]) and str(pace_only["reason"]).contains("nothing to undo"),
		"a log with only a pace change has nothing to undo")


func _check_undo_accepted_press() -> void:
	var log: Array = [["pace", false], ["act", "down"]]
	var plan: Dictionary = RunLog.undo_plan(0, false, log)
	expect(bool(plan["ok"]), "an accepted press can be undone")
	var expected: Dictionary = RunLog.replay(0, false, [["pace", false]])["state"]
	expect(plan["state"] == expected, "undo gives the state the room had before the press")
	expect(plan["log"] == [["pace", false]], "undo keeps only the entries before the press")
	expect(plan["state"]["pos"] == RoomData.definition(0)["start"], "the figure is back at the start")


func _check_refused_press_removed() -> void:
	# Walking down from the start reaches the bottom row; a second step down is off the board.
	var log: Array = [["act", "down"], ["act", "down"]]
	var accepted: Array = []
	RunLog.replay_with_outcomes(0, false, log, accepted)
	expect(bool(accepted[0]) and not bool(accepted[1]), "the second step down is refused")
	var plan: Dictionary = RunLog.undo_plan(0, false, log)
	expect(bool(plan["ok"]), "a refused press after an accepted one does not block undo")
	expect(plan["log"] == [], "undo drops the accepted press and the refused one after it")
	expect(plan["state"] == Rules.new_room(0), "undo returns the room to its opening state")


func _check_hint_blocks_undo() -> void:
	# Four steps up into the shut exit are refused and earn the nudge; then one
	# accepted step down (away from the gate) is the press the nudge follows.
	var with_hint: Array = [["act", "up"], ["act", "up"], ["act", "up"], ["act", "up"],
		["act", "down"], ["hint"]]
	expect(int(RunLog.replay(0, false, with_hint)["state"]["hints"]) == 1,
		"four refused steps earn a nudge in this room")
	var blocked: Dictionary = RunLog.undo_plan(0, false, with_hint)
	expect(not bool(blocked["ok"]) and str(blocked["reason"]) ==
		"A nudge was shown after that press, so it stays.",
		"a nudge shown after the press keeps it")
	var press_after: Array = with_hint.duplicate(true)
	press_after.append(["act", "up"])
	var plan: Dictionary = RunLog.undo_plan(0, false, press_after)
	expect(bool(plan["ok"]), "a press made after the nudge can be undone")
	expect(plan["log"] == with_hint, "undoing the later press keeps the nudge")
	expect(int(plan["state"]["hints"]) == 1, "the nudge stays shown after the undo")


func _check_solved_refused() -> void:
	var solved_log: Array = [["act", "down"], ["act", "up"], ["act", "up"]]
	expect(Rules.is_solved(RunLog.replay(0, false, solved_log)["state"]),
		"the test log passes room one")
	var plan: Dictionary = RunLog.undo_plan(0, false, solved_log)
	expect(not bool(plan["ok"]) and str(plan["reason"]) == "This room is already passed.",
		"a passed room cannot be undone")


func _check_fuzz() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = FUZZ_SEED
	var undone: int = 0
	for round_index in range(FUZZ_ROUNDS):
		var room: int = rng.randi_range(0, RoomData.count() - 1)
		var gentle: bool = rng.randf() < 0.5
		var target: int = rng.randi_range(1, 25)
		var log: Array = []
		for step in range(target):
			var roll: float = rng.randf()
			var entry: Array
			if roll < 0.1:
				entry = ["t", 1.5]
			elif roll < 0.18:
				entry = ["pace", rng.randf() < 0.5]
			else:
				entry = ["act", FUZZ_VERBS[rng.randi_range(0, FUZZ_VERBS.size() - 1)]]
			log.append(entry)
			if Rules.is_solved(RunLog.replay(room, gentle, log)["state"]):
				break
		var before: Array = log.duplicate(true)
		var plan: Dictionary = RunLog.undo_plan(room, gentle, log)
		expect(log == before, "fuzz round %d leaves its input log unchanged" % round_index)
		if not bool(plan["ok"]):
			expect(str(plan["reason"]) != "", "fuzz round %d gives a reason when refused" % round_index)
			continue
		undone += 1
		var new_log: Array = plan["log"]
		var shared: int = 0
		while shared < new_log.size() and shared < log.size() and new_log[shared] == log[shared]:
			shared += 1
		var tail_is_pace: bool = true
		for index in range(shared, new_log.size()):
			if _kind(new_log[index]) != "pace":
				tail_is_pace = false
		expect(tail_is_pace and new_log.size() <= log.size(),
			"fuzz round %d keeps a prefix of the log plus pace changes" % round_index)
		var rebuilt: Dictionary = RunLog.replay(room, gentle, new_log)
		expect(bool(rebuilt["ok"]) and rebuilt["state"] == plan["state"],
			"fuzz round %d replays the planned log to the planned state" % round_index)
		expect(not Rules.is_solved(plan["state"]), "fuzz round %d undoes to an unsolved room" % round_index)
		expect(_accepted_count(room, gentle, new_log) == _accepted_count(room, gentle, log) - 1,
			"fuzz round %d removes exactly one accepted press" % round_index)
	print("Gateless Gate undo fuzz: %d of %d random rooms undone" % [undone, FUZZ_ROUNDS])


func _check_input_unchanged() -> void:
	var log: Array = [["pace", false], ["act", "down"], ["t", 2.5], ["act", "up"]]
	var before: Array = log.duplicate(true)
	var plan: Dictionary = RunLog.undo_plan(0, false, log)
	expect(bool(plan["ok"]), "the input log case plans an undo")
	expect(log == before, "undo_plan leaves the input log unchanged")
	plan["log"].append(["hint"])
	expect(log == before, "editing the returned log does not change the input log")
