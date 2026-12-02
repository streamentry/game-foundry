extends SceneTree
## Per-stretch checks for all 60 stretches on Normal and Slow.
##   keep-everything loses, constant steering loses, and drifting (letting go when
##   calm) wins with all five pieces dropped. Slow's drifting margin is never below
##   Normal's, compared in whole Fluster points. The difficulty ramp rises by bucket.
##   Opening (stretches 1 to 5): keep-everything survives at least 60% of the river on
##   stretches 1 to 3 (Normal and Slow), no single bump adds more than 35 Fluster, and the
##   keep-everything outcome at stretch 1 does not depend on the frame step (1/60 vs 1/10 s).

const Policy = preload("res://tests/policy.gd")
const Rules = preload("res://scripts/river_rules.gd")
const Stretches = preload("res://scripts/stretches.gd")
const Copy = preload("res://scripts/copy.gd")
const BUCKET: int = 12
const OPENING_COUNT: int = 5
const OPENING_SURVIVE_COUNT: int = 3
const OPENING_SURVIVE_MIN: float = 0.6
const OPENING_BUMP_MAX: float = 35.0
const FRAME_FINE: float = 1.0 / 60.0
const FRAME_COARSE: float = 1.0 / 10.0
const FRAME_TOLERANCE: float = 0.10

var checks: int = 0
var failures: int = 0
var ramp: Array = []


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	expect(Stretches.COUNT >= 50, "at least 50 stretches are authored (have %d)" % Stretches.COUNT)
	for i in range(Stretches.COUNT):
		_check_content(i)
		_check_twist(i)
	_check_ramp()
	_check_opening()
	_check_frame_size()
	_check_names()
	_check_design_plan()
	var seen: Dictionary = {}
	for i in range(Stretches.COUNT):
		var cfg: Dictionary = Stretches.config(i)
		var signature: String = "%s|%s|%s" % [str(cfg["width"]), str((cfg["boats"][0] as Dictionary)["y"]), str(cfg["length"])]
		expect(not seen.has(signature), "stretch %d is not a copy of an earlier stretch" % (i + 1))
		seen[signature] = true
	print("Empty Boat levels: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_content(index: int) -> void:
	var cfg: Dictionary = Stretches.config(index)
	expect(Stretches._build(index) == cfg, "stretch %d is the same river every time it is built" % (index + 1))
	var calm: Array = cfg["calm"]
	expect(float(calm[1]) > float(calm[0]), "stretch %d has calm water to drift in" % (index + 1))
	var boats: Array = cfg["boats"]
	expect(boats.size() >= 24, "stretch %d has at least 24 boats" % (index + 1))
	var clear: bool = true
	for boat in boats:
		if float(boat["y"]) > float(calm[0]) - 50.0 and float(boat["y"]) < float(calm[1]) + 50.0:
			clear = false
	expect(clear, "stretch %d keeps other boats out of its calm water" % (index + 1))
	var width: float = float(cfg["width"])
	expect(width >= 74.0 and width <= 100.0, "stretch %d river width is between 74 and 100" % (index + 1))


func _check_twist(index: int) -> void:
	var label: String = "stretch %d" % (index + 1)
	var margins: Dictionary = {}
	for pace in ["normal", "slow"]:
		var keep: Dictionary = Policy.play(index, pace, "keep")
		var steady: Dictionary = Policy.play(index, pace, "steady")
		var drift: Dictionary = Policy.play(index, pace, "drifter")
		var keep_state: Dictionary = keep["state"]
		var steady_state: Dictionary = steady["state"]
		var drift_state: Dictionary = drift["state"]
		expect(Rules.is_over(keep_state) and not Rules.is_won(keep_state), "%s %s: keep-everything loses" % [label, pace])
		expect(not Rules.is_won(steady_state), "%s %s: constant steering loses" % [label, pace])
		expect(Rules.is_won(drift_state), "%s %s: letting go when calm wins" % [label, pace])
		expect(int(drift["drops"]) == Rules.ITEMS.size(), "%s %s: drifter lets go of all five pieces" % [label, pace])
		margins[pace] = floorf(Rules.margin(drift_state))
		if pace == "normal":
			ramp.append({"index": index, "hits": int(drift_state["hits"]), "margin": Rules.margin(drift_state)})
	expect(margins["slow"] >= margins["normal"], "%s: drifter margin on Slow (%d) is not below Normal (%d)" % [label, int(margins["slow"]), int(margins["normal"])])


## Opening stretches are survivable long enough to learn the drop rule, but keep-everything still loses.
func _check_opening() -> void:
	for i in range(OPENING_COUNT):
		var label: String = "stretch %d" % (i + 1)
		var fresh: Dictionary = Rules.new_run(i, "normal")
		var full_bump: float = Rules.bump_cost(fresh, Rules.total_mass(fresh))
		expect(full_bump <= OPENING_BUMP_MAX, "%s: a full-cargo bump adds at most %d Fluster (%.1f)" % [label, int(OPENING_BUMP_MAX), full_bump])
		for pace in ["normal", "slow"]:
			for policy in ["keep", "steady", "drifter"]:
				var played: Dictionary = Policy.play(i, pace, policy)
				expect(float(played["max_bump"]) <= OPENING_BUMP_MAX, "%s %s %s: no single bump adds more than %d Fluster (max %.1f)" % [label, pace, policy, int(OPENING_BUMP_MAX), float(played["max_bump"])])
	for i in range(OPENING_SURVIVE_COUNT):
		for pace in ["normal", "slow"]:
			var keep: Dictionary = Policy.play(i, pace, "keep")["state"]
			var fraction: float = Rules.progress_ratio(keep)
			expect(Rules.is_over(keep) and not Rules.is_won(keep), "stretch %d %s: keep-everything still loses before the mouth" % [i + 1, pace])
			expect(fraction >= OPENING_SURVIVE_MIN, "stretch %d %s: keep-everything survives at least 60%% of the river (%.2f)" % [i + 1, pace, fraction])


## The simulator runs at low frame rates, so the same stretch and policy must give the same outcome at 1/60 and 1/10 s.
func _check_frame_size() -> void:
	for pace in ["normal", "slow"]:
		var fine: Dictionary = Policy.play(0, pace, "keep", FRAME_FINE)["state"]
		var coarse: Dictionary = Policy.play(0, pace, "keep", FRAME_COARSE)["state"]
		var fine_fraction: float = Rules.progress_ratio(fine)
		var coarse_fraction: float = Rules.progress_ratio(coarse)
		print("frame check stretch 1 %s: 1/60 s %s at %.3f, 1/10 s %s at %.3f" % [pace, fine["status"], fine_fraction, coarse["status"], coarse_fraction])
		expect(fine["status"] == coarse["status"] and Rules.is_over(fine), "stretch 1 %s: keep-everything loses at 1/60 s and at 1/10 s" % pace)
		expect(absf(fine_fraction - coarse_fraction) <= FRAME_TOLERANCE * fine_fraction, "stretch 1 %s: survival is within 10%% at 1/60 s (%.3f) and 1/10 s (%.3f)" % [pace, fine_fraction, coarse_fraction])


## Names and reaches are labels: one distinct, short, plain name per stretch, grouped in reaches of twelve.
func _check_names() -> void:
	expect(Stretches.NAMES.size() == Stretches.COUNT, "there is one name per stretch (have %d)" % Stretches.NAMES.size())
	expect(Stretches.REACHES.size() * Stretches.REACH_SIZE == Stretches.COUNT, "five reaches of twelve cover all stretches")
	var seen: Dictionary = {}
	for i in range(Stretches.NAMES.size()):
		var label: String = str(Stretches.NAMES[i]).to_lower()
		expect(not seen.has(label), "stretch %d has a distinct name" % (i + 1))
		seen[label] = true
		expect(label.length() >= 3 and label.length() <= 16, "stretch %d name is 3 to 16 characters" % (i + 1))
		for word in Copy.HIDDEN_RULE_WORDS:
			expect(label.find(word) < 0, "stretch %d name does not give away the rule (%s)" % [i + 1, word])
	var last_reach: int = 0
	for i in range(Stretches.COUNT):
		var reach: int = Stretches.reach_of(i)
		expect(reach >= last_reach, "reach numbers never go back (stretch %d)" % (i + 1))
		last_reach = reach
	expect(Stretches.reach_of(0) == 0 and Stretches.reach_of(59) == 4, "stretch 1 is in the first reach and stretch 60 in the last")
	for i in range(Stretches.COUNT):
		var ends: bool = [11, 23, 35, 47, 59].has(i)
		expect(Stretches.is_reach_end(i) == ends, "stretch %d reach end is %s" % [i + 1, str(ends)])


## Average drifter bumps and margin per bucket of stretches. The last bucket must be harder than the first.
func _check_ramp() -> void:
	var buckets: Array = []
	for b in range(ceili(float(Stretches.COUNT) / float(BUCKET))):
		buckets.append({"hits": 0.0, "margin": 0.0, "n": 0})
	for row in ramp:
		var b: int = int(row["index"]) / BUCKET
		buckets[b]["hits"] += float(row["hits"])
		buckets[b]["margin"] += float(row["margin"])
		buckets[b]["n"] += 1
	var first: Dictionary = buckets[0]
	var last: Dictionary = buckets[buckets.size() - 1]
	var first_hits: float = float(first["hits"]) / float(first["n"])
	var last_hits: float = float(last["hits"]) / float(last["n"])
	var first_margin: float = float(first["margin"]) / float(first["n"])
	var last_margin: float = float(last["margin"]) / float(last["n"])
	for b in range(buckets.size()):
		var bucket: Dictionary = buckets[b]
		print("ramp stretches %02d-%02d: drifter bumps %.2f, margin %.1f" % [
			b * BUCKET + 1, mini((b + 1) * BUCKET, Stretches.COUNT), float(bucket["hits"]) / float(bucket["n"]), float(bucket["margin"]) / float(bucket["n"])])
	expect(last_hits > first_hits, "the ramp rises: last bucket drifter bumps (%.2f) beat the first (%.2f)" % [last_hits, first_hits])
	expect(last_margin < first_margin, "the ramp rises: last bucket margin (%.1f) is below the first (%.1f)" % [last_margin, first_margin])


## The DESIGN.md level plan names every reach with its stretch range, so the plan cannot drift from the code.
func _check_design_plan() -> void:
	var design: String = FileAccess.get_file_as_string("res://DESIGN.md")
	expect(design != "", "DESIGN.md is readable")
	for r in range(Stretches.REACHES.size()):
		var first: int = r * Stretches.REACH_SIZE + 1
		var last: int = first + Stretches.REACH_SIZE - 1
		var row: String = "| %s | %d–%d |" % [Stretches.REACHES[r], first, last]
		expect(design.contains(row), "DESIGN.md level plan has the row '%s'" % row)
