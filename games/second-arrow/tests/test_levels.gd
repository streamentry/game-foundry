extends SceneTree
## Per-stage checks for The Second Arrow. Kept apart from test_rules.gd so the rule
## checks stay fast. Runs every stage under four policies:
##   absorb   ABSORB every First Arrow, one tap every 2 s on the nearest arrow
##   dodge    DODGE every First Arrow, the same tap cadence (the dodge-every-time test)
##   imperfect ABSORB every First Arrow, taps every 2.5 s and 3 s, and one tap in
##            five misses (deterministic)
## Slow must be won by absorb and lost by dodge on every stage. Normal must be won
## by absorb on every stage, and imperfect play must lose on at least a fifth of
## stages from stage 20 on.

const Rules = preload("res://scripts/second_arrow_rules.gd")
const Stages = preload("res://scripts/stages.gd")
const Copy = preload("res://scripts/copy.gd")

const POLICY_ABSORB: int = 0
const POLICY_DODGE: int = 1
const POLICY_IMPERFECT: int = 2
const TICK: float = 0.25
const TIME_LIMIT: float = 600.0
const TAP_GAP: float = 2.0
const IMPERFECT_GAPS: Array = [2.5, 3.0]
const IMPERFECT_MISS_EVERY: int = 5
const LATE_FROM: int = 20
const MIN_LOST_SHARE: float = 0.2
const TOLERANCE: float = 0.0001

var checks: int = 0
var failures: int = 0
var slow_absorb_low: Dictionary = {}
var normal_absorb_won: Array = []
var imperfect_won: Dictionary = {}
var imperfect_late_total: int = 0
var imperfect_late_lost: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## One run of a stage under a policy. Taps happen only when an arrow is on the ridge.
func _play(stage: Dictionary, pace: String, policy: int) -> Dictionary:
	var st: Dictionary = Rules.new_run_with(int(stage["seed"]), pace, stage["config"])
	var next_tap: float = 0.0
	var taps: int = 0
	while Rules.is_playing(st) and float(st["time"]) < TIME_LIMIT:
		if st["incoming"] and st["stance"] == Rules.STANCE_NONE:
			st = (Rules.dodge(st) if policy == POLICY_DODGE else Rules.absorb(st))["state"]
		var now: float = float(st["time"])
		if now >= next_tap:
			var id: int = Rules.nearest_arrow_id(st)
			if id >= 0:
				taps += 1
				if not (policy == POLICY_IMPERFECT and taps % IMPERFECT_MISS_EVERY == 0):
					st = Rules.dissolve(st, id)["state"]
				next_tap = now + _gap_after(policy, taps)
		st = Rules.step(st, TICK)["state"]
	return st


func _gap_after(policy: int, taps: int) -> float:
	if policy == POLICY_IMPERFECT:
		return IMPERFECT_GAPS[0] if taps % 2 == 1 else IMPERFECT_GAPS[1]
	return TAP_GAP


func _check_stage_list() -> void:
	expect(Stages.STAGE_COUNT >= 60, "at least 60 stages (have %d)" % Stages.STAGE_COUNT)
	var seeds: Dictionary = {}
	for i in range(1, Stages.STAGE_COUNT + 1):
		expect(Stages.stage(i) == Stages.stage(i), "stage %d is the same every time" % i)
		seeds[int(Stages.stage(i)["seed"])] = true
	expect(seeds.size() == Stages.STAGE_COUNT, "every stage has its own seed")
	expect(int(Stages.stage(0)["index"]) == 1 and int(Stages.stage(999)["index"]) == Stages.STAGE_COUNT,
		"stage indexes outside the range clamp to it")
	var first: Dictionary = Stages.stage(1)["config"]
	expect(int(first["waves"]) == 6 and is_equal_approx(float(first["gap_scale"]), 1.0)
		and is_equal_approx(float(first["speed_scale"]), 0.9), "stage 1 is the gentlest stage")
	var previous: Dictionary = first
	for i in range(2, Stages.STAGE_COUNT + 1):
		var current: Dictionary = Stages.stage(i)["config"]
		expect(int(current["waves"]) >= int(previous["waves"]), "waves never fall at stage %d" % i)
		expect(float(current["speed_scale"]) >= float(previous["speed_scale"]) - TOLERANCE,
			"Normal speed never falls at stage %d" % i)
		expect(float(current["gap_scale"]) <= float(previous["gap_scale"]) + TOLERANCE,
			"wave gaps never grow at stage %d" % i)
		expect(int(current["waves"]) <= Rules.MAX_WAVES, "waves stay within the rules limit at stage %d" % i)
		var normal_config: Dictionary = Rules.normalized_config(current)
		expect(absf(float(normal_config["speed_scale"]) - float(current["speed_scale"])) < TOLERANCE
			and absf(float(normal_config["gap_scale"]) - float(current["gap_scale"])) < TOLERANCE,
			"stage %d settings are inside the rules' accepted ranges" % i)
		previous = current


func _check_slow_is_never_stricter() -> void:
	expect(Rules.pace_speed(Rules.PACE_SLOW) < Rules.pace_speed(Rules.PACE_NORMAL),
		"Slow drift is slower than Normal before any stage scale")
	expect(Rules.pace_interval_min(Rules.PACE_SLOW) >= Rules.pace_interval_min(Rules.PACE_NORMAL),
		"Slow never shortens the shortest wave gap")
	expect(Rules.pace_interval_max(Rules.PACE_SLOW) >= Rules.pace_interval_max(Rules.PACE_NORMAL),
		"Slow never shortens the longest wave gap")
	expect(Rules.pace_lead(Rules.PACE_SLOW) >= Rules.pace_lead(Rules.PACE_NORMAL),
		"Slow gives at least as much warning")
	for i in range(1, Stages.STAGE_COUNT + 1):
		var config: Dictionary = Stages.stage(i)["config"]
		expect(Rules.SLOW_SPEED < Rules.NORMAL_SPEED * float(config["speed_scale"]) + TOLERANCE,
			"Slow drift is not faster than Normal on stage %d" % i)


func _check_twist_per_stage() -> void:
	for i in range(1, Stages.STAGE_COUNT + 1):
		var stage: Dictionary = Stages.stage(i)
		var slow_absorb: Dictionary = _play(stage, Rules.PACE_SLOW, POLICY_ABSORB)
		var slow_dodge: Dictionary = _play(stage, Rules.PACE_SLOW, POLICY_DODGE)
		var normal_absorb: Dictionary = _play(stage, Rules.PACE_NORMAL, POLICY_ABSORB)
		var normal_imperfect: Dictionary = _play(stage, Rules.PACE_NORMAL, POLICY_IMPERFECT)
		expect(Rules.is_won(slow_absorb), "Slow: absorb and dissolve wins stage %d" % i)
		expect(Rules.is_lost(slow_dodge), "Slow: dodging every time loses stage %d" % i)
		expect(Rules.is_won(normal_absorb), "Normal: absorb and dissolve wins stage %d" % i)
		var bucket: int = int(stage["bucket"])
		if not slow_absorb_low.has(bucket):
			slow_absorb_low[bucket] = 1000.0
		slow_absorb_low[bucket] = minf(float(slow_absorb_low[bucket]), float(slow_absorb["stats"]["low"]))
		normal_absorb_won.append(Rules.is_won(normal_absorb))
		imperfect_won[i] = Rules.is_won(normal_imperfect)
		if i >= LATE_FROM:
			imperfect_late_total += 1
			imperfect_late_lost += int(Rules.is_lost(normal_imperfect))
		print("stage %2d  Normal absorb %s (lowest %.1f)  Normal imperfect %s (lowest %.1f)  Slow absorb %s" % [
			i, "won" if Rules.is_won(normal_absorb) else "lost", float(normal_absorb["stats"]["low"]),
			"won" if Rules.is_won(normal_imperfect) else "lost", float(normal_imperfect["stats"]["low"]),
			"won" if Rules.is_won(slow_absorb) else "lost",
		])


func _check_imperfect_is_at_risk() -> void:
	var needed: int = ceili(MIN_LOST_SHARE * imperfect_late_total)
	expect(imperfect_late_lost >= needed,
		"imperfect play loses at least %d of %d stages from stage %d (lost %d)" % [
			needed, imperfect_late_total, LATE_FROM, imperfect_late_lost])
	var wins_early: int = 0
	for i in range(1, LATE_FROM):
		wins_early += int(imperfect_won[i])
	expect(wins_early >= 1, "imperfect play can still win the opening stages")
	var repeat: Dictionary = _play(Stages.stage(LATE_FROM), Rules.PACE_NORMAL, POLICY_IMPERFECT)
	var again: Dictionary = _play(Stages.stage(LATE_FROM), Rules.PACE_NORMAL, POLICY_IMPERFECT)
	expect(repeat == again, "the imperfect policy is deterministic")


## Difficulty table: Normal imperfect win rate and lowest Slow steadiness per bucket.
func _print_ramp_table() -> void:
	print("Difficulty ramp (stage buckets; 10 stages each)")
	print("bucket   normal imperfect win rate   slow absorb lowest steadiness   normal absorb win rate")
	for b in range(Stages.bucket_count()):
		var wins: int = 0
		var careful: int = 0
		var total: int = 0
		for i in range(1, Stages.STAGE_COUNT + 1):
			if Stages.bucket(i) != b:
				continue
			total += 1
			wins += int(imperfect_won[i])
			careful += int(normal_absorb_won[i - 1])
		var low: float = float(slow_absorb_low.get(b, 0.0))
		print("%-8s %3d%% (%d of %d)              %5.1f                          %3d%%" % [
			Stages.bucket_label(b), roundi(100.0 * wins / total), wins, total, low,
			roundi(100.0 * careful / total)])


func _check_spawn_bonus_is_normal_only() -> void:
	var bonus: Dictionary = Rules.default_config()
	bonus["spawn_bonus"] = 1
	for pace in [Rules.PACE_SLOW, Rules.PACE_NORMAL]:
		var st: Dictionary = Rules.new_run_with(7, pace, bonus)
		var guard: int = 0
		while int(st["landed"]) < 1 and Rules.is_playing(st) and guard < 4000:
			guard += 1
			if st["incoming"] and st["stance"] == Rules.STANCE_NONE:
				st = Rules.absorb(st)["state"]
			st = Rules.step(st, TICK)["state"]
		var spawns: int = -1
		for event in st["events"]:
			if event["kind"] == "land":
				spawns = int(event["spawns"])
				break
		var base: Vector2i = Rules.landing_bounds(Rules.STANCE_ABSORB)
		var extra: int = 1 if pace == Rules.PACE_NORMAL else 0
		expect(spawns >= base.x + extra and spawns <= base.y + extra,
			"spawn bonus applies to %s only (spawned %d)" % [pace, spawns])


func _check_config_is_clamped() -> void:
	expect(Rules.normalized_config("nonsense") == Rules.default_config(), "non-dictionary config falls back to defaults")
	var wild: Dictionary = Rules.normalized_config({"waves": 999, "gap_scale": 9.0, "spawn_bonus": -4,
		"speed_scale": -1.0, "curve_chance": 3.0})
	expect(int(wild["waves"]) == Rules.MAX_WAVES and float(wild["gap_scale"]) == 2.0,
		"waves and gap scale are clamped")
	expect(int(wild["spawn_bonus"]) == 0 and float(wild["speed_scale"]) == 0.5 and float(wild["curve_chance"]) == 1.0,
		"spawn bonus, speed and chance are clamped")


func _check_hints() -> void:
	expect(Rules.hint_tier(Rules.HINT_LOSSES - 1) == 0, "no hint before the first losses")
	expect(Rules.hint_tier(0) == 0 and Copy.hint_for_tier(0) == "", "no hint text at tier 0")
	expect(Rules.hint_tier(Rules.HINT_LOSSES) == 1, "a question hint after %d losses" % Rules.HINT_LOSSES)
	expect(Rules.hint_tier(Rules.PLAIN_HINT_LOSSES - 1) == 1, "the plainer hint waits")
	expect(Rules.hint_tier(Rules.PLAIN_HINT_LOSSES) == 2, "a plainer hint after %d losses" % Rules.PLAIN_HINT_LOSSES)
	expect(Copy.hint_for_tier(1).find("?") >= 0, "the first hint is a question")
	expect(Copy.hint_for_tier(2) != Copy.hint_for_tier(1), "the second hint differs from the first")


func _initialize() -> void:
	_check_stage_list()
	_check_slow_is_never_stricter()
	_check_twist_per_stage()
	_check_imperfect_is_at_risk()
	_print_ramp_table()
	_check_spawn_bonus_is_normal_only()
	_check_config_is_clamped()
	_check_hints()
	print("The Second Arrow levels: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
