extends SceneTree
## Garden catalogue and the per-garden twist.
## For EVERY garden: the sweep-near-peak player passes it, the cling player fails it.
## Also prints the difficulty ramp by 10-garden bucket and checks that it rises.

const Rules = preload("res://scripts/dust_rules.gd")
const Gardens = preload("res://scripts/gardens.gd")
const GardenRun = preload("res://scripts/garden_run.gd")
const Sim = preload("res://tests/sim_policies.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	expect(Gardens.count() >= 50, "at least fifty gardens (%d)" % Gardens.count())
	var buckets: Array = []
	var sweep_fail: Array = []
	var cling_pass: Array = []
	for index in range(Gardens.count()):
		var garden: Dictionary = Gardens.garden(index)
		expect(JSON.stringify(Gardens.garden(index)) == JSON.stringify(garden), "garden %d is deterministic" % index)
		expect(Rules.valid_board(Rules.board_from_layout(garden["layout"], int(garden["seed"]))), "garden %d builds a valid board" % index)
		expect(int(garden["target"]) >= 1 and int(garden["placements"]) >= 1, "garden %d has a target and a budget" % index)

		var near: Dictionary = Sim.play(index, Sim.SWEEP_NEAR_PEAK)
		var cling: Dictionary = Sim.play(index, Sim.CLING)
		var near_all: Dictionary = Sim.play(index, Sim.SWEEP_NEAR_PEAK, true)
		var late_all: Dictionary = Sim.play(index, Sim.SWEEP_LATE, true)
		var cling_all: Dictionary = Sim.play(index, Sim.CLING, true)
		if not bool(near["passed"]):
			sweep_fail.append(index)
		if bool(cling["passed"]):
			cling_pass.append(index)
		expect(bool(near["passed"]), "garden %d: sweeping near the peak passes it (banked %d of %d)" % [index, int(near["banked"]), int(near["target"])])
		expect(not bool(cling["passed"]), "garden %d: clinging fails it (banked %d of %d)" % [index, int(cling["banked"]), int(cling["target"])])
		expect(String(near["status"]) != GardenRun.PLAYING and String(cling["status"]) != GardenRun.PLAYING, "garden %d: both attempts end" % index)
		expect(int(near_all["banked"]) >= int(garden["target"]), "garden %d: the sweep total reaches the target" % index)
		expect(int(cling_all["banked"]) < int(garden["target"]), "garden %d: the cling total stays under the target" % index)

		var bucket: int = index / 10
		if buckets.size() <= bucket:
			buckets.append({"near": [], "late": [], "late_pass": 0, "cling_max": 0, "targets": []})
		var row: Dictionary = buckets[bucket]
		row["near"].append(float(near_all["banked"]) / float(garden["target"]))
		row["late"].append(int(late_all["banked"]))
		row["targets"].append(int(garden["target"]))
		if int(late_all["banked"]) >= int(garden["target"]):
			row["late_pass"] = int(row["late_pass"]) + 1
		row["cling_max"] = maxi(int(row["cling_max"]), int(cling_all["banked"]))
		buckets[bucket] = row

	print("Garden  | sweep margin (mean x target) | sweep-late passes | cling max banked")
	var previous_margin: float = INF
	var previous_late: int = 10
	for bucket in range(buckets.size()):
		var row: Dictionary = buckets[bucket]
		var margins: Array = row["near"]
		var mean: float = 0.0
		for value in margins:
			mean += float(value)
		mean /= float(margins.size())
		print("%2d-%2d  | %.2f (min %.2f)                  | %d of 10            | %d" % [
			bucket * 10 + 1, bucket * 10 + 10, mean, _min(margins), int(row["late_pass"]), int(row["cling_max"]),
		])
		expect(mean <= previous_margin + 0.0001, "ramp: sweep margin falls from bucket to bucket (bucket %d)" % bucket)
		expect(int(row["late_pass"]) <= previous_late, "ramp: sweep-late passes fall from bucket to bucket (bucket %d)" % bucket)
		previous_margin = mean
		previous_late = int(row["late_pass"])

	expect(sweep_fail.is_empty(), "every garden is passed by sweeping near the peak (failed: %s)" % str(sweep_fail))
	expect(cling_pass.is_empty(), "no garden is passed by clinging (passed: %s)" % str(cling_pass))
	_check_names()
	print("Dust & Gold levels: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## Garden names: one per garden, distinct, short, and free of digits. Stage names and notes
## cover every stage. The title sits beside the unchanged "Garden %d" name.
func _check_names() -> void:
	var names: Array = Gardens.NAMES
	expect(names.size() == Gardens.COUNT, "one name per garden (%d names)" % names.size())
	var seen: Dictionary = {}
	for index in range(names.size()):
		var text: String = String(names[index])
		expect(not seen.has(text), "garden name '%s' is distinct" % text)
		seen[text] = true
		expect(text.length() >= 3 and text.length() <= 18, "garden name '%s' is 3 to 18 characters" % text)
		var has_digit: bool = false
		for position in range(text.length()):
			var code: int = text.unicode_at(position)
			has_digit = has_digit or (code >= 48 and code <= 57)
		expect(not has_digit, "garden name '%s' has no digits" % text)
		var garden: Dictionary = Gardens.garden(index)
		expect(String(garden["title"]) == text, "garden %d title is its name" % index)
		expect(String(garden["name"]) == "Garden %d" % (index + 1), "garden %d keeps the name 'Garden %d'" % [index, index + 1])
	expect(Gardens.STAGE_NAMES.size() == Gardens.STAGES.size(), "one stage name per stage")
	expect(Gardens.STAGE_NOTES.size() == Gardens.STAGES.size(), "one stage note per stage")
	for stage in range(Gardens.STAGES.size()):
		expect(Gardens.stage_name(stage) == String(Gardens.STAGE_NAMES[stage]), "stage %d name is in place" % stage)
		expect(Gardens.stage_note(stage).begins_with("New here: "), "stage %d note says what is new" % stage)


func _min(values: Array) -> float:
	var low: float = INF
	for value in values:
		low = minf(low, float(value))
	return low
