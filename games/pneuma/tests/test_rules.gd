extends SceneTree
## Pure rules checks for Pneuma: courses, the steady and panic rhythms,
## the fighting-versus-letting-go contrast, turbulence, determinism and bad input.

const Rules = preload("res://scripts/breath_rules.gd")
const Courses = preload("res://scripts/courses.gd")

const DT: float = 1.0 / 60.0
const LIMIT: float = 120.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## Hold 1 second, release 2 seconds. Scale time for Slow pace.
func _steady_hold(t: float, pace_scale: float) -> bool:
	return fmod(t, 3.0 / pace_scale) < 1.0 / pace_scale


func _panic_hold(t: float) -> bool:
	return int(floor(t / 0.1)) % 2 == 0


## Fighting: hold whenever below the next gate's centre, so it chatters at the target.
func _fighting_hold(flight: Dictionary) -> bool:
	var target: float = float(Rules.next_gate(flight).get("cy", 50.0))
	return float(flight["y"]) < target


## Letting go: hold only when clearly below the target and release once clearly above.
func _letting_go_hold(flight: Dictionary, previous: bool) -> bool:
	var target: float = float(Rules.next_gate(flight).get("cy", 50.0))
	var y: float = float(flight["y"])
	if y < target - 4.0:
		return true
	if y > target + 4.0:
		return false
	return previous


func _fly(level: int, pace: String, controller: String) -> Dictionary:
	var flight: Dictionary = Rules.new_flight(Rules.new_course(level), pace)
	var scale: float = float(Rules.PACE_SCALE[pace])
	var t: float = 0.0
	var holding: bool = false
	while not Rules.finished(flight) and not Rules.crashed(flight) and t < LIMIT:
		match controller:
			"steady":
				holding = _steady_hold(t, scale)
			"panic":
				holding = _panic_hold(t)
			"fighting":
				holding = _fighting_hold(flight)
			"letting_go":
				holding = _letting_go_hold(flight, holding)
		var result: Dictionary = Rules.step(flight, DT, holding)
		flight = result["state"]
		t += DT
	return flight


func _max_turbulence(level: int, controller: String) -> float:
	var flight: Dictionary = Rules.new_flight(Rules.new_course(level))
	var peak: float = 0.0
	var t: float = 0.0
	for i in range(int(3.0 / DT)):
		var holding: bool = _panic_hold(t) if controller == "panic" else _steady_hold(t, 1.0)
		flight = Rules.step(flight, DT, holding)["state"]
		peak = maxf(peak, Rules.turbulence(flight))
		t += DT
	return peak


func _initialize() -> void:
	_check_courses()
	_check_flight_setup()
	_check_steady_rhythm()
	_check_panic_and_contrast()
	_check_turbulence()
	_check_motion()
	_check_determinism()
	_check_invalid_input()
	_check_endings()
	print("Pneuma rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_courses() -> void:
	expect(Courses.COUNT == 5, "five handmade courses")
	expect(Rules.new_course(-1).is_empty() and Rules.new_course(Courses.COUNT).is_empty(),
		"out-of-range course level gives empty course")
	var previous_gap: float = 999.0
	var previous_gates: int = 0
	for level in range(Courses.COUNT):
		var course: Dictionary = Rules.new_course(level)
		expect(Courses.valid(course), "course %d is valid" % level)
		var gap: float = float(course["gates"][0]["h"])
		expect(gap < previous_gap, "course %d is narrower than the one before" % level)
		expect(course["gates"].size() > previous_gates, "course %d has more gates" % level)
		previous_gap = gap
		previous_gates = course["gates"].size()
	var broken: Dictionary = Rules.new_course(1)
	broken["gates"][2]["x"] = 0.0
	expect(not Courses.valid(broken), "unsorted gates are rejected")
	expect(Rules.new_flight(broken).is_empty(), "invalid course gives no flight")
	expect(Rules.new_flight(Rules.new_course(0), "fast").is_empty(), "unknown pace gives no flight")


func _check_flight_setup() -> void:
	var course: Dictionary = Rules.new_course(0)
	var flight: Dictionary = Rules.new_flight(course)
	expect(flight["status"] == "flying", "new flight is flying")
	expect(Rules.turbulence(flight) == 0.0 and Rules.passed_gates(flight) == 0, "new flight starts calm and ungated")
	expect(Rules.next_gate(flight)["x"] == course["gates"][0]["x"], "first gate is next")
	course["gates"][0]["cy"] = 1.0
	expect(float(flight["course"]["gates"][0]["cy"]) != 1.0, "flight does not alias the course")


func _check_steady_rhythm() -> void:
	for level in range(Courses.COUNT):
		var flight: Dictionary = _fly(level, "normal", "steady")
		expect(Rules.finished(flight), "steady 1s/2s rhythm finishes course %d" % level)
	var narrow: Dictionary = _fly(4, "normal", "steady")
	expect(Rules.passed_gates(narrow) == Rules.new_course(4)["gates"].size(),
		"steady rhythm passes every gate of the narrowest course")
	expect(Rules.turbulence(narrow) < 0.4, "steady rhythm keeps turbulence low")
	var slow: Dictionary = _fly(4, "slow", "steady")
	expect(Rules.finished(slow), "Slow pace finishes the narrowest course with the same rhythm stretched")


func _check_panic_and_contrast() -> void:
	var panic: Dictionary = _fly(4, "normal", "panic")
	expect(Rules.crashed(panic), "panic tapping every 0.1 s crashes the narrowest course")
	expect(String(panic["reason"]).find("gate") >= 0 or String(panic["reason"]).find("ground") >= 0 \
		or String(panic["reason"]).find("ceiling") >= 0, "panic crash gives a reason")
	expect(Rules.crashed(_fly(2, "normal", "panic")), "panic tapping fails a narrow lane")
	expect(_max_turbulence(0, "panic") > 0.9, "panic tapping drives turbulence near its maximum")
	var fighting: Dictionary = _fly(2, "normal", "fighting")
	var letting_go: Dictionary = _fly(2, "normal", "letting_go")
	expect(Rules.crashed(fighting), "fighting the target (chatter) fails the narrow lane")
	expect(Rules.finished(letting_go), "letting go (hysteresis) clears the same narrow lane")
	expect(Rules.passed_gates(letting_go) > Rules.passed_gates(fighting),
		"letting go passes more gates than fighting on the same course")
	expect(_max_turbulence(2, "steady") < 0.4, "steady rhythm stays low on the same course")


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


func _check_motion() -> void:
	var flight: Dictionary = Rules.new_flight(Rules.new_course(0))
	var before: float = float(flight["y"])
	for i in range(30):
		flight = Rules.step(flight, DT, true)["state"]
	expect(float(flight["y"]) > before + 5.0, "holding lifts the kite")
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
	expect(Rules.breath_level(Rules.new_flight(Rules.new_course(0))) == 0.0, "breath guide starts at zero")
	var mid: Dictionary = Rules.new_flight(Rules.new_course(0))
	mid["t"] = 1.0
	expect(absf(Rules.breath_level(mid) - 1.0) < 0.001, "breath guide peaks at the end of its inhale third")
	var lows: bool = true
	for i in range(100):
		mid["t"] = float(i) * 0.05
		var level: float = Rules.breath_level(mid)
		lows = lows and level >= 0.0 and level <= 1.0
	expect(lows, "breath guide stays between 0 and 1")


func _check_determinism() -> void:
	var first: Dictionary = _fly(3, "normal", "panic")
	var second: Dictionary = _fly(3, "normal", "panic")
	expect(first == second, "panic run is identical across runs")
	var steady_a: Dictionary = _fly(3, "normal", "steady")
	var steady_b: Dictionary = _fly(3, "normal", "steady")
	expect(steady_a == steady_b, "steady run is identical across runs")
	var seeded_a: Dictionary = Rules.new_flight(Rules.new_course(0), "normal", 3)
	var seeded_b: Dictionary = Rules.new_flight(Rules.new_course(0), "normal", 4)
	for i in range(200):
		seeded_a = Rules.step(seeded_a, DT, _panic_hold(i * DT))["state"]
		seeded_b = Rules.step(seeded_b, DT, _panic_hold(i * DT))["state"]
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
	var ceiling: Dictionary = _fly_until_ceiling()
	expect(Rules.crashed(ceiling) and String(ceiling["reason"]).find("ceiling") >= 0,
		"holding forever crashes into the ceiling")
	var ground: Dictionary = Rules.new_flight(Rules.new_course(0))
	for i in range(600):
		ground = Rules.step(ground, DT, false)["state"]
		if Rules.crashed(ground):
			break
	expect(Rules.crashed(ground) and String(ground["reason"]).find("ground") >= 0,
		"releasing forever crashes into the ground")
	var course_one: Dictionary = _fly(0, "normal", "steady")
	expect(Rules.passed_gates(course_one) == 4 and Rules.finished(course_one), "every gate counted once on a clear")
	expect(Rules.next_gate(course_one).is_empty(), "no next gate after the last one")


func _fly_until_ceiling() -> Dictionary:
	var flight: Dictionary = Rules.new_flight(Rules.new_course(0))
	for i in range(1200):
		flight = Rules.step(flight, DT, true)["state"]
		if Rules.crashed(flight):
			break
	return flight
