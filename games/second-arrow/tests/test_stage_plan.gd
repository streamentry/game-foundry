extends SceneTree
## Stage-plan evidence for The Second Arrow. Checks the sixty stage names, the
## stage seeds, the wave count curve and that no two stages share a wave-schedule
## fingerprint under either pace. The fingerprint is the First Arrow timetable
## (telegraph due times and labels) plus the Second Arrow count of each landing,
## recorded while the run is played with ABSORB on every incoming arrow and one
## dissolve tap every 2 s (the same careful policy as test_levels.gd). That
## schedule does not depend on the player's choices, so it is the same for any
## policy. Kept apart from test_levels.gd, which checks how stages play.

const Rules = preload("res://scripts/second_arrow_rules.gd")
const Stages = preload("res://scripts/stages.gd")

const TICK: float = 0.25
const TIME_LIMIT: float = 600.0
const TAP_GAP: float = 2.0
const FORBIDDEN_WORDS: PackedStringArray = ["health", "heal", "pain", "mood", "brain", "memory", "cure", "therapy"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _check_names() -> void:
	var names: PackedStringArray = Stages.NAMES
	expect(names.size() == Stages.STAGE_COUNT, "one name per stage (have %d)" % names.size())
	var seen: Dictionary = {}
	for i in range(names.size()):
		var name: String = names[i]
		expect(name.strip_edges() != "", "stage %d has a non-empty name" % (i + 1))
		expect(name.split(" ", false).size() == 2, "stage %d name is two words: %s" % [i + 1, name])
		seen[name] = true
		var lower: String = name.to_lower()
		for word in FORBIDDEN_WORDS:
			expect(lower.find(word) < 0, "stage %d name avoids '%s': %s" % [i + 1, word, name])
	expect(seen.size() == names.size(), "every stage name is unique")
	expect(Stages.stage_name(1) == names[0], "stage_name(1) is the first name")
	expect(Stages.stage_name(Stages.STAGE_COUNT) == names[names.size() - 1], "stage_name(last) is the last name")
	expect(Stages.stage_name(0) == names[0] and Stages.stage_name(999) == names[names.size() - 1],
		"stage_name clamps out-of-range indexes")


func _check_seeds() -> void:
	var seeds: Dictionary = {}
	for i in range(1, Stages.STAGE_COUNT + 1):
		seeds[int(Stages.stage(i)["seed"])] = true
	expect(seeds.size() == Stages.STAGE_COUNT, "all %d stage seeds are unique" % Stages.STAGE_COUNT)


func _check_wave_curve() -> void:
	var previous: int = -1
	for i in range(1, Stages.STAGE_COUNT + 1):
		var waves: int = int(Stages.stage(i)["config"]["waves"])
		expect(waves >= previous, "waves never fall at stage %d" % i)
		previous = waves


## Schedule-only fingerprint of one stage under one pace. Plays ABSORB on each
## incoming arrow so the run reaches its last wave, then joins the telegraph
## times and labels with the Second Arrow count of each landing. Returns the
## fingerprint and the number of telegraphs (one per wave).
func _schedule(stage: Dictionary, pace: String) -> Dictionary:
	var st: Dictionary = Rules.new_run_with(int(stage["seed"]), pace, stage["config"])
	var next_tap: float = 0.0
	while Rules.is_playing(st) and float(st["time"]) < TIME_LIMIT:
		if st["incoming"] and st["stance"] == Rules.STANCE_NONE:
			st = Rules.absorb(st)["state"]
		var now: float = float(st["time"])
		if now >= next_tap:
			var id: int = Rules.nearest_arrow_id(st)
			if id >= 0:
				st = Rules.dissolve(st, id)["state"]
			next_tap = now + TAP_GAP
		st = Rules.step(st, TICK)["state"]
	var parts: PackedStringArray = []
	var telegraphs: int = 0
	for event in st["events"]:
		if event["kind"] == "telegraph":
			telegraphs += 1
			parts.append("T%.3f:%d" % [float(event["due"]), int(event["label"])])
		elif event["kind"] == "land":
			parts.append("L%d" % int(event["spawns"]))
	return {"print": "|".join(parts), "telegraphs": telegraphs}


func _check_schedules() -> void:
	for pace in [Rules.PACE_SLOW, Rules.PACE_NORMAL]:
		var seen_schedules: Dictionary = {}
		for i in range(1, Stages.STAGE_COUNT + 1):
			var stage: Dictionary = Stages.stage(i)
			var schedule: Dictionary = _schedule(stage, pace)
			var waves: int = int(stage["config"]["waves"])
			expect(int(schedule["telegraphs"]) == waves,
				"%s stage %d has one First Arrow per wave (%d of %d)" % [pace, i, schedule["telegraphs"], waves])
			expect(String(schedule["print"]) != "", "%s stage %d has a schedule" % [pace, i])
			var key: String = String(schedule["print"])
			expect(not seen_schedules.has(key), "%s stage %d does not repeat an earlier stage's schedule" % [pace, i])
			seen_schedules[key] = i
		print("%s: %d distinct schedule fingerprints" % [pace, seen_schedules.size()])


func _initialize() -> void:
	_check_names()
	_check_seeds()
	_check_wave_curve()
	_check_schedules()
	print("Stage plan: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
