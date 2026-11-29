extends RefCounted
## Test-only player policies and a headless flight runner. Each policy decides
## the hold input from the flight it can see; none reads the hidden rule.
## Rhythm timing is in world time, so Slow pace stretches the same plan.

const Rules = preload("res://scripts/breath_rules.gd")
const DT: float = 1.0 / 60.0
const LIMIT: float = 400.0
const HOLD_RELEASE_RHYTHMS: Array = [[1.0, 2.0], [1.5, 3.0], [2.0, 4.0]]
const PANIC_HALVES: Array = [0.1, 0.2, 0.3]
const BAND: float = 0.5


## Hold for hold seconds, release for the rest of the period (world time).
static func steady(world_t: float, hold: float, period: float) -> bool:
	return fmod(world_t, period) < hold


## Toggle the hold input every half seconds.
static func panic(world_t: float, half: float) -> bool:
	return int(floor(world_t / half)) % 2 == 0


## Chatter around the target height: hold whenever below the next gate centre.
static func fighting(flight: Dictionary) -> bool:
	var target: float = float(Rules.next_gate(flight).get("cy", 50.0))
	return float(flight["y"]) < target


## Letting go: a small dead band around the target. Lift only when clearly low,
## let go only when clearly high, and keep the last input inside the band.
static func letting_go(flight: Dictionary, previous: bool) -> bool:
	var target: float = float(Rules.next_gate(flight).get("cy", 50.0))
	var y: float = float(flight["y"])
	if y < target - BAND:
		return true
	if y > target + BAND:
		return false
	return previous


## Runs a flight to its end. Returns the final state plus the worst gate margin
## (gap half-height minus radius minus distance from the gap centre, at crossing)
## and the peak air value.
static func run(level: int, pace: String, seed: int, controller: Callable) -> Dictionary:
	var flight: Dictionary = Rules.new_flight(Rules.new_course(level), pace, seed)
	var scale: float = float(Rules.PACE_SCALE[pace])
	var real_t: float = 0.0
	var holding: bool = false
	var worst: float = INF
	var peak: float = 0.0
	var passed: int = 0
	while not Rules.finished(flight) and not Rules.crashed(flight) and real_t < LIMIT:
		var world_t: float = real_t * scale
		holding = controller.call(flight, world_t, holding)
		var upcoming: Dictionary = Rules.next_gate(flight)
		var result: Dictionary = Rules.step(flight, DT, holding)
		flight = result["state"]
		real_t += DT
		peak = maxf(peak, Rules.turbulence(flight))
		if Rules.passed_gates(flight) > passed and not upcoming.is_empty():
			passed = Rules.passed_gates(flight)
			var slack: float = float(upcoming["h"]) * 0.5 - Rules.KITE_RADIUS
			worst = minf(worst, slack - absf(float(flight["y"]) - float(upcoming["cy"])))
	return {
		"finished": Rules.finished(flight),
		"gates": Rules.passed_gates(flight),
		"of": flight["course"]["gates"].size(),
		"margin": worst,
		"peak": peak,
		"reason": String(flight["reason"]),
		"real_t": real_t,
	}


static func steady_controller(hold: float, period: float) -> Callable:
	return func(_flight: Dictionary, world_t: float, _holding: bool) -> bool:
		return steady(world_t, hold, period)


static func panic_controller(half: float) -> Callable:
	return func(_flight: Dictionary, world_t: float, _holding: bool) -> bool:
		return panic(world_t, half)


static func fighting_controller() -> Callable:
	return func(flight: Dictionary, _world_t: float, _holding: bool) -> bool:
		return fighting(flight)


static func letting_go_controller() -> Callable:
	return func(flight: Dictionary, _world_t: float, holding: bool) -> bool:
		return letting_go(flight, holding)
