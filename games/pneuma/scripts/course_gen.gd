extends RefCounted
## Generated Pneuma courses 6 to 60. Each course depends only on its level, so
## the same level always builds the same course. Gate heights come from a
## simulated steady rhythm plus a small offset, so every gap can be flown.

const Kinematics = preload("res://scripts/kinematics.gd")

const FIRST_LEVEL: int = 5
const FIRST_X: float = 150.0
const START_Y: float = 50.0
const DT: float = 1.0 / 60.0
const KITE_RADIUS: float = 2.0
const GAP_START: float = 10.0
const GAP_END: float = 8.0
const LEVELS_SPAN: float = 54.0
const OFFSET_SHARE: float = 0.25
const WIND_SHARE: float = 0.3
const WIND_FIRST_INDEX: int = 10
const WIND_LENGTH: float = 30.0
const WIND_LEAD: float = 40.0
const RHYTHMS: Array = [[1.0, 2.0], [1.5, 3.0], [2.0, 4.0]]
const ADJECTIVES: PackedStringArray = ["Quiet", "Long", "Pale", "Still", "Low", "Clear", "Cold", "Windward", "Thin"]
const NOUNS: PackedStringArray = ["Reach", "Lantern", "Ferry", "Shoal", "Ridge", "Harbour", "Cove"]


static func make(level: int) -> Dictionary:
	var idx: int = level - FIRST_LEVEL
	var rhythm: Array = RHYTHMS[idx % RHYTHMS.size()]
	var hold: float = float(rhythm[0])
	var period: float = hold + float(rhythm[1])
	var gate_count: int = 5 + mini(9, floori(float(idx) / 5.0))
	var gap: float = GAP_START - (GAP_START - GAP_END) * float(idx) / LEVELS_SPAN
	var tolerance: float = gap * 0.5 - KITE_RADIUS
	var spacing: float = Kinematics.FORWARD_SPEED * period
	var winds: Array = _winds(idx, gate_count, spacing, tolerance)
	var times: Array = []
	for i in range(gate_count):
		times.append((FIRST_X + spacing * float(i)) / Kinematics.FORWARD_SPEED)
	var calm: Array = _sample(hold, period, [], times)
	var gates: Array = []
	for i in range(gate_count):
		var wobble: float = sin(0.9 * float(i) + 0.37 * float(idx))
		gates.append({
			"x": FIRST_X + spacing * float(i),
			"cy": float(calm[i]) + OFFSET_SHARE * tolerance * wobble,
			"h": gap,
		})
	return {
		"level": level,
		"name": ADJECTIVES[idx % ADJECTIVES.size()] + " " + NOUNS[idx % NOUNS.size()],
		"length": FIRST_X + spacing * float(gate_count),
		"gates": gates,
		"winds": winds,
		"rhythm": [hold, float(rhythm[1])],
	}


## Crosswinds start at WIND_FIRST_INDEX, on every second course, before one gate.
static func _winds(idx: int, gate_count: int, spacing: float, tolerance: float) -> Array:
	if idx < WIND_FIRST_INDEX or idx % 2 == 1:
		return []
	var gate: int = 1 + floori(float(idx) / 2.0) % (gate_count - 1)
	var x: float = FIRST_X + spacing * float(gate)
	var sign_now: float = 1.0 if floori(float(idx) / 2.0) % 2 == 0 else -1.0
	return [{"x0": x - WIND_LEAD, "x1": x - WIND_LEAD + WIND_LENGTH,
		"drift": sign_now * WIND_SHARE * tolerance}]


static func wind_drift(winds: Array, x: float) -> float:
	var total: float = 0.0
	for zone in winds:
		if x >= float(zone["x0"]) and x < float(zone["x1"]):
			total += float(zone["drift"])
	return total


## Kite height at each requested time for a steady rhythm, with no buffet.
static func _sample(hold: float, period: float, winds: Array, times: Array) -> Array:
	var out: Array = []
	var base: float = START_Y
	var vy: float = 0.0
	var t: float = 0.0
	var next: int = 0
	while next < times.size():
		if t + 0.000001 >= float(times[next]):
			out.append(base)
			next += 1
			continue
		var holding: bool = fmod(t, period) < hold
		var drift: float = wind_drift(winds, Kinematics.FORWARD_SPEED * t)
		var moved: Dictionary = Kinematics.vertical(vy, base, holding, DT, drift)
		vy = float(moved["vy"])
		base = float(moved["base_y"])
		t += DT
	return out
