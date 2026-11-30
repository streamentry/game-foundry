extends SceneTree
## Course set checks: 60 courses, valid and unique; every course has a steady
## rhythm that finishes it at Normal and at Slow, while the panic toggle fails it
## at every tested interval; Slow is never stricter than Normal; and the
## difficulty ramp by 10-course bucket.

const Rules = preload("res://scripts/breath_rules.gd")
const Courses = preload("res://scripts/courses.gd")
const Policies = preload("res://tests/flight_policies.gd")

const BUCKET: int = 10
const SEEDS: Array = [1, 2]

var checks: int = 0
var failures: int = 0
var table: Array = []


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_check_set()
	_check_twist_per_course()
	_check_ramp()
	print("Pneuma levels: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_set() -> void:
	expect(Courses.COUNT == 60, "60 courses (have %d)" % Courses.COUNT)
	expect(Rules.new_course(Courses.COUNT).is_empty() and Rules.new_course(-1).is_empty(), "out-of-range level gives no course")
	var names: Dictionary = {}
	for level in range(Courses.COUNT):
		var course: Dictionary = Rules.new_course(level)
		expect(Courses.valid(course), "course %d is valid" % (level + 1))
		expect(int(course["level"]) == level, "course %d reports its own level" % (level + 1))
		expect(not names.has(course["name"]), "course %d name is unique" % (level + 1))
		names[course["name"]] = level
		expect(Rules.new_course(level)["gates"] == course["gates"], "course %d is deterministic" % (level + 1))
	var handmade: Array = [44.0, 30.0, 18.0, 13.0, 10.0]
	for level in range(Courses.HANDMADE):
		expect(float(Rules.new_course(level)["gates"][0]["h"]) == handmade[level], "handmade course %d keeps its gap" % (level + 1))
	var windy: int = -1
	for level in range(Courses.COUNT):
		if not Rules.new_course(level)["winds"].is_empty():
			windy = level
			break
	expect(windy >= 0, "some course has a crosswind zone")
	if windy >= 0:
		var broken: Dictionary = Rules.new_course(windy)
		broken["winds"][0]["drift"] = 99.0
		expect(not Courses.valid(broken), "a crosswind stronger than the limit is rejected")
		var zero_width: Dictionary = Rules.new_course(windy)
		zero_width["winds"][0]["x1"] = zero_width["winds"][0]["x0"]
		expect(not Courses.valid(zero_width), "an empty crosswind zone is rejected")
	var wind_count: int = 0
	for level in range(Courses.COUNT):
		wind_count += Rules.new_course(level)["winds"].size()
	expect(wind_count >= 5, "crosswind zones appear in later courses (%d)" % wind_count)


func _check_twist_per_course() -> void:
	for level in range(Courses.COUNT):
		var label: String = "course %d" % (level + 1)
		var normal_passes: int = 0
		var best: Dictionary = {}
		for rhythm in Policies.HOLD_RELEASE_RHYTHMS:
			var hold: float = float(rhythm[0])
			var period: float = hold + float(rhythm[1])
			var controller: Callable = Policies.steady_controller(hold, period)
			var at_normal: Dictionary = Policies.run(level, "normal", SEEDS[0], controller)
			if not at_normal["finished"]:
				continue
			normal_passes += 1
			var at_slow: Dictionary = Policies.run(level, "slow", SEEDS[0], controller)
			expect(at_slow["finished"], "%s: Slow is never stricter than Normal for the %.1f/%.1f rhythm" % [label, hold, period - hold])
			if best.is_empty() or float(at_normal["margin"]) > float(best["margin"]):
				best = {"margin": at_normal["margin"], "peak": at_normal["peak"], "hold": hold, "period": period}
		expect(normal_passes > 0, "%s: a steady rhythm finishes it at Normal" % label)
		if best.is_empty():
			continue
		for seed in SEEDS:
			var steady_seed: Dictionary = Policies.run(level, "normal", seed,
				Policies.steady_controller(float(best["hold"]), float(best["period"])))
			expect(steady_seed["finished"], "%s seed %d: its steady rhythm still finishes" % [label, seed])
		for half in Policies.PANIC_HALVES:
			var panic: Dictionary = Policies.run(level, "normal", SEEDS[0], Policies.panic_controller(float(half)))
			expect(not panic["finished"], "%s: switching every %.1f s fails it" % [label, half])
		if level < Courses.HANDMADE:
			for seed in SEEDS:
				var fighting: Dictionary = Policies.run(level, "normal", seed, Policies.fighting_controller())
				var letting: Dictionary = Policies.run(level, "normal", seed, Policies.letting_go_controller())
				expect(int(letting["gates"]) >= int(fighting["gates"]),
					"%s seed %d: letting go passes at least as many gates as chattering" % [label, seed])
		table.append({"level": level, "gap": float(Rules.new_course(level)["gates"][0]["h"]),
			"margin": float(best["margin"]), "peak": float(best["peak"]),
			"winds": Rules.new_course(level)["winds"].size()})


func _check_ramp() -> void:
	var rows: Array = []
	var previous_gap: float = INF
	var previous_margin: float = INF
	var bucket: int = 0
	while bucket * BUCKET < Courses.COUNT:
		var gap: float = INF
		var margin: float = INF
		var peak: float = 0.0
		var winds: int = 0
		var rows_here: int = 0
		for level in range(bucket * BUCKET, mini(Courses.COUNT, (bucket + 1) * BUCKET)):
			var course: Dictionary = Rules.new_course(level)
			gap = minf(gap, float(course["gates"][0]["h"]))
			winds += course["winds"].size()
			rows_here += 1
			for entry in table:
				if entry["level"] == level:
					margin = minf(margin, float(entry["margin"]))
					peak = maxf(peak, float(entry["peak"]))
		rows.append({"bucket": bucket, "gap": gap, "margin": margin, "peak": peak, "winds": winds})
		bucket += 1
	for row in rows:
		var first: int = int(row["bucket"]) * BUCKET + 1
		var last: int = mini(Courses.COUNT, (int(row["bucket"]) + 1) * BUCKET)
		print("Ramp courses %02d-%02d: min gap %.2f, best steady margin %.2f, peak air %.2f, crosswinds %d" % [
			first, last, row["gap"], row["margin"], row["peak"], row["winds"]])
	for row in rows:
		expect(float(row["gap"]) <= previous_gap, "ramp: gaps narrow or hold from bucket %d" % int(row["bucket"]))
		expect(float(row["margin"]) <= previous_margin + 0.001, "ramp: best steady margin shrinks from bucket %d" % int(row["bucket"]))
		previous_gap = float(row["gap"])
		previous_margin = float(row["margin"])
	expect(float(rows[rows.size() - 1]["gap"]) < float(rows[0]["gap"]), "ramp: the last bucket is narrower than the first")
	expect(float(rows[rows.size() - 1]["margin"]) < float(rows[0]["margin"]), "ramp: the last bucket has less margin than the first")
	expect(int(rows[rows.size() - 1]["winds"]) > int(rows[0]["winds"]), "ramp: crosswinds appear later")
