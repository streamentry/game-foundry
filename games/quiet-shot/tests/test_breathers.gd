extends SceneTree
## Breathers (QA checklist L6). Same difficulty score as tools/levelgen/quiet-shot.py:
## score = 8.0 / window + reflections + (targets - 3), window = total width (deg) of
## winning aims in the 0.05 deg sweep from -85 to -10. Board 1 must be among the 3
## easiest. Breathers are boards 9, 18, ..., 198 (every 9th board, 1-based); each window is
## the breather and the board either side of it.

const Rules = preload("res://scripts/ray_rules.gd")
const Factory = preload("res://scripts/board_factory.gd")
const BREATHERS: Array = [9, 18, 27, 36, 45, 54, 63, 72, 81, 90, 99, 108, 117, 126, 135, 144, 153, 162, 171, 180, 189, 198]

var checks: int = 0
var failures: int = 0

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)

func _window(level: Dictionary) -> float:
	var won_steps: int = 0
	for k in range(1501):
		var angle: float = -85.0 + float(k) * 0.05
		if Rules.simulate(level, angle)["won"]:
			won_steps += 1
	return float(won_steps) * 0.05

func _score(level: Dictionary, index: int) -> float:
	var window: float = _window(level)
	var reflections: int = int(Rules.simulate(level, Factory.authored_angle(index))["reflections"])
	var targets: int = level["targets"].size()
	return 8.0 / window + float(reflections) + float(targets - 3)

func _initialize() -> void:
	var levels: Array = []
	var scores: Array = []
	var bands: Array = []
	for index in range(Factory.COUNT):
		var level: Dictionary = Factory.make(index)
		levels.append(level)
		scores.append(_score(level, index))
		bands.append(level["mirrors"].size())
		print("board %2d %-16s score %.3f mirrors %d" % [index + 1, level["name"], scores[index], bands[index]])

	var easier: int = 0
	for index in range(1, Factory.COUNT):
		if scores[index] < scores[0]:
			easier += 1
	expect(easier <= 2, "board 1 is among the 3 easiest (%d boards are easier)" % easier)

	for p in BREATHERS:
		var found: bool = false
		for q in [p - 2, p - 1, p]:  # 0-based slots of boards p-1, p, p+1
			if q <= 0 or q + 1 >= Factory.COUNT:
				continue
			var total: float = 0.0
			var same: int = 0
			for j in range(maxi(0, q - 4), q):
				if bands[j] == bands[q]:
					total += scores[j]
					same += 1
			var below_before: bool = same == 0 or scores[q] < total / float(same)
			if below_before and scores[q] < scores[q + 1]:
				found = true
		expect(found, "a breather exists in window %d-%d" % [p - 1, p + 1])

	print("Quiet Shot breathers: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
