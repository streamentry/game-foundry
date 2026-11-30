extends SceneTree
## Pure rules checks for Pneuma: flight setup, motion, turbulence, gusts,
## crosswinds, endings, bad input, and the twist: chattering and dodging lose,
## letting go wins, per course and per seed.

const Rules = preload("res://scripts/breath_rules.gd")
const Courses = preload("res://scripts/courses.gd")
const Policies = preload("res://tests/flight_policies.gd")

const DT: float = 1.0 / 60.0
const TWIST_LEVELS: int = 10
const TWIST_SEEDS: Array = [1, 2, 3]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_check_setup()
	_check_motion()
	_check_turbulence()
	_check_crosswind()
	_check_breath_guide()
	_check_twist()
	_check_determinism()
	_check_invalid_input()
	_check_endings()
	print("Pneuma rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_setup() -> void:
	var course: Dictionary = Rules.new_course(0)
	var flight: Dictionary = Rules.new_flight(course)
	expect(flight["status"] == "flying", "new flight is flying")
	expect(Rules.turbulence(flight) == 0.0 and Rules.passed_gates(flight) == 0, "new flight starts calm and ungated")
	expect(Rules.next_gate(flight)["x"] == course["gates"][0]["x"], "first gate is next")
	course["gates"][0]["cy"] = 1.0
	expect(float(flight["course"]["gates"][0]["cy"]) != 1.0, "flight does not alias the course")
	expect(Rules.new_flight(Rules.new_course(0), "fast").is_empty(), "unknown pace gives no flight")
	var broken: Dictionary = Rules.new_course(1)
	broken["gates"][2]["x"] = 0.0
	expect(Rules.new_flight(broken).is_empty(), "invalid course gives no flight")
	expect(Rules.lift_share(flight) > 0.0 and Rules.lift_share(flight) < 1.0, "lift share is a fraction of the ceiling")


func _check_motion() -> void:
	var flight: Dictionary = Rules.new_flight(Rules.new_course(0))
	var before: float = float(flight["y"])
	var lift_before: float = Rules.lift_share(flight)
	for i in range(30):
		flight = Rules.step(flight, DT, true)["state"]
	expect(float(flight["y"]) > before + 5.0, "holding lifts the kite")
	expect(Rules.lift_share(flight) > lift_before, "holding raises the lift share")
	var released: Dictionary = Rules.step(flight, DT, false)["state"]
	var sinking: float = float(released["vy"])
	expect(sinking < float(flight["vy"]) and sinking > 0.0, "release eases vertical speed down, not instantly")
	for i in range(120):
		released = Rules.step(released, DT, false)["state"]
	expect(float(released["vy"]) < -5.0, "a long release sinks at its target speed")
	var normal: Dictionary = Rules.new_flight(Rules.new_course(0), "normal")
	var slow: Dictionary = Rules.new_flight(Rules.new_course(0), "slow")
	for i in range(60):
		normal = Rules.step(normal, DT, false)["state"]
		slow = Rules.step(slow, DT, false)["state"]
	expect(absf(float(slow["x"]) - 0.75 * float(normal["x"])) < 0.01, "Slow pace scales forward speed to 0.75")


func _check_turbulence() -> void:
	var flight: Dictionary = Rules.new_flight(Rules.new_course(0))
	flight = Rules.step(flight, DT, true)["state"]
	expect(int(flight["switches"]) == 1, "first hold counts as one switch")
	var raised: float = Rules.turbulence(flight)
	expect(raised > 0.1, "a switch raises turbulence")
	for i in range(120):
		flight = Rules.step(flight, DT, true)["state"]
	expect(Rules.turbulence(flight) < raised * 0.5, "steady holding decays turbulence")
	expect(int(flight["switches"]) == 1, "holding without change adds no switches")
	flight = Rules.step(flight, DT, false)["state"]
	expect(int(flight["switches"]) == 2, "release counts as a switch")
	expect(Rules.turbulence(flight) <= 1.0, "turbulence is capped at 1")
	expect(Rules.buffet_offset(Rules.new_flight(Rules.new_course(0))) == 0.0, "no turbulence means no buffet")
	var slow: Dictionary = Rules.new_flight(Rules.new_course(0), "slow")
	var normal: Dictionary = Rules.new_flight(Rules.new_course(0), "normal")
	for i in range(90):
		slow = Rules.step(slow, DT, i % 40 < 20)["state"]
		normal = Rules.step(normal, DT, i % 40 < 20)["state"]
	expect(absf(float(slow["world_t"]) - 0.75 * float(normal["world_t"])) < 0.0001, "Slow runs world time at 0.75")


func _check_crosswind() -> void:
	var course: Dictionary = Rules.new_course(0)
	course["winds"] = [{"x0": 0.0, "x1": 100.0, "drift": 3.0}]
	expect(Rules.wind_at(course, 50.0) == 3.0 and Rules.wind_at(course, 150.0) == 0.0, "crosswind acts only inside its zone")
	var calm: Dictionary = Rules.new_flight(Rules.new_course(0))
	var pushed: Dictionary = Rules.new_flight(course)
	for i in range(60):
		calm = Rules.step(calm, DT, false)["state"]
		pushed = Rules.step(pushed, DT, false)["state"]
	expect(float(pushed["base_y"]) > float(calm["base_y"]) + 1.0, "a crosswind pushes the kite up")


func _check_breath_guide() -> void:
	var flight: Dictionary = Rules.new_flight(Rules.new_course(0))
	expect(Rules.breath_level(flight) == 0.0, "breath guide starts at zero")
	var mid: Dictionary = Rules.new_flight(Rules.new_course(0))
	mid["world_t"] = 1.0
	expect(absf(Rules.breath_level(mid) - 1.0) < 0.001, "breath guide peaks at the end of its first third")
	var inside: bool = true
	for i in range(100):
		mid["world_t"] = float(i) * 0.05
		var level: float = Rules.breath_level(mid)
		inside = inside and level >= 0.0 and level <= 1.0
	expect(inside, "breath guide stays between 0 and 1")


## Chattering at the target and dodging by fast toggles lose; letting go, with a
## small dead band, never does worse and beats chattering on at least ten
## level and seed pairs across the first ten courses.
func _check_twist() -> void:
	var better: int = 0
	for level in range(TWIST_LEVELS):
		for seed in TWIST_SEEDS:
			var letting: Dictionary = Policies.run(level, "normal", seed, Policies.letting_go_controller())
			var chatter: Dictionary = Policies.run(level, "normal", seed, Policies.fighting_controller())
			var dodge: Dictionary = Policies.run(level, "normal", seed, Policies.panic_controller(0.2))
			var label: String = "course %d seed %d" % [level + 1, seed]
			expect(int(letting["gates"]) >= int(chatter["gates"]), "%s: letting go is never worse than chattering" % label)
			if int(letting["gates"]) > int(chatter["gates"]):
				better += 1
			expect(not dodge["finished"], "%s: switching every 0.2 s is lost" % label)
	expect(better >= 10, "letting go beats chattering on at least 10 level and seed pairs (got %d)" % better)
	print("Pneuma twist: letting go beats chattering on %d of %d level and seed pairs" % [better, TWIST_LEVELS * TWIST_SEEDS.size()])


func _check_determinism() -> void:
	var first: Dictionary = Policies.run(3, "normal", 4, Policies.panic_controller(0.2))
	var second: Dictionary = Policies.run(3, "normal", 4, Policies.panic_controller(0.2))
	expect(first["gates"] == second["gates"] and first["peak"] == second["peak"], "panic run is identical across runs")
	var seeded_a: Dictionary = Rules.new_flight(Rules.new_course(0), "normal", 3)
	var seeded_b: Dictionary = Rules.new_flight(Rules.new_course(0), "normal", 4)
	for i in range(200):
		var holding: bool = Policies.panic(i * DT, 0.2)
		seeded_a = Rules.step(seeded_a, DT, holding)["state"]
		seeded_b = Rules.step(seeded_b, DT, holding)["state"]
	expect(absf(float(seeded_a["y"]) - float(seeded_b["y"])) > 0.0001, "wind seed changes the gusts")


func _check_invalid_input() -> void:
	var flight: Dictionary = Rules.new_flight(Rules.new_course(0))
	var snapshot: Dictionary = flight.duplicate(true)
	var zero: Dictionary = Rules.step(flight, 0.0, true)
	expect(not zero["ok"] and zero["state"] == snapshot, "zero dt is refused and state unchanged")
	var negative: Dictionary = Rules.step(flight, -0.1, true)
	expect(not negative["ok"] and negative["state"] == snapshot, "negative dt is refused")
	var huge: Dictionary = Rules.step(flight, 1.0, true)
	expect(not huge["ok"] and huge["state"] == snapshot, "dt over the maximum frame is refused")
	expect(Rules.step({}, DT, true)["ok"] == false, "empty state is refused")
	var good: Dictionary = Rules.step(flight, DT, true)
	expect(good["ok"] and flight == snapshot, "a valid step does not mutate its input")
	var ended: Dictionary = flight.duplicate(true)
	ended["status"] = "crashed"
	expect(not Rules.step(ended, DT, true)["ok"], "a crashed flight does not advance")


func _check_endings() -> void:
	var ceiling: Dictionary = Rules.new_flight(Rules.new_course(0))
	for i in range(1200):
		ceiling = Rules.step(ceiling, DT, true)["state"]
		if Rules.crashed(ceiling):
			break
	expect(Rules.crashed(ceiling) and String(ceiling["reason"]).find("ceiling") >= 0, "holding forever crashes into the ceiling")
	var ground: Dictionary = Rules.new_flight(Rules.new_course(0))
	for i in range(600):
		ground = Rules.step(ground, DT, false)["state"]
		if Rules.crashed(ground):
			break
	expect(Rules.crashed(ground) and String(ground["reason"]).find("ground") >= 0, "releasing forever crashes into the ground")
	var clear: Dictionary = Policies.run(0, "normal", 1, Policies.steady_controller(1.0, 3.0))
	expect(clear["finished"] and int(clear["gates"]) == int(clear["of"]), "every gate is counted once on a clear")
