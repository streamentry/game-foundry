extends RefCounted
## Handmade Pneuma courses. A gate is {"x", "cy", "h"}: its position along the
## course, the centre of its gap and the gap height, in world units
## (height runs 0 to 100, higher is up).

const COUNT: int = 5
const FIRST_X: float = 150.0
const SPACING: float = 90.0
## Gate spacing equals three seconds of flight at Normal pace, the length of one
## steady breath cycle, so a steady rhythm meets each gate at the same height.
const CENTRE: float = 64.1

const SPECS: Array = [
	{"name": "Still Reeds", "gap": 44.0, "offsets": [0.0, 0.0, 0.0, 0.0]},
	{"name": "Open Current", "gap": 30.0, "offsets": [0.0, 1.0, 0.0, -1.0, 0.0]},
	{"name": "Narrow Lane", "gap": 18.0, "offsets": [0.0, 1.0, -1.0, 0.0, 0.5, 0.0]},
	{"name": "Thin Draft", "gap": 13.0, "offsets": [0.0, 1.0, -0.5, 0.5, 0.0, -1.0, 0.0]},
	{"name": "Needle Gap", "gap": 10.0, "offsets": [0.0, 0.5, -0.5, 0.0, 1.0, -1.0, 0.0, 0.5]},
]


static func make(level: int) -> Dictionary:
	if level < 0 or level >= COUNT:
		return {}
	var spec: Dictionary = SPECS[level]
	var offsets: Array = spec["offsets"]
	var gates: Array = []
	for i in range(offsets.size()):
		gates.append({
			"x": FIRST_X + SPACING * float(i),
			"cy": CENTRE + float(offsets[i]),
			"h": float(spec["gap"]),
		})
	return {
		"level": level,
		"name": spec["name"],
		"length": FIRST_X + SPACING * float(offsets.size()),
		"gates": gates,
	}


static func _is_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT]


static func _gate_ok(gate: Variant) -> bool:
	if typeof(gate) != TYPE_DICTIONARY:
		return false
	var g: Dictionary = gate
	return _is_number(g.get("x")) and _is_number(g.get("cy")) and _is_number(g.get("h")) \
		and float(g["h"]) > 0.0


static func valid(course: Dictionary) -> bool:
	if typeof(course.get("gates")) != TYPE_ARRAY or not _is_number(course.get("length")):
		return false
	var gates: Array = course["gates"]
	if gates.is_empty():
		return false
	var previous_x: float = -INF
	for gate in gates:
		if not _gate_ok(gate):
			return false
		var x: float = float(gate["x"])
		if x <= previous_x:
			return false
		previous_x = x
	return float(course["length"]) > previous_x
