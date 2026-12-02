extends SceneTree
## Dust & Gold seam card geometry: deterministic jagged line, ease-out reveal and partial
## polylines. Pure: no scene, no clock.

const Seam = preload("res://scripts/seam.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	for seed_value in [9001, 9002, 4801, 77]:
		var line: PackedVector2Array = Seam.points(seed_value)
		var last: int = line.size() - 1
		expect(line == Seam.points(seed_value), "seed %d gives the same line twice" % seed_value)
		expect(line[0].x == 0.0 and line[last].x == 1.0, "seed %d runs from x 0 to x 1" % seed_value)
		expect(line[0].y == 0.5 and line[last].y == 0.5, "seed %d starts and ends at y 0.5" % seed_value)
		var rising: bool = true
		var banded: bool = true
		for index in range(line.size()):
			banded = banded and line[index].y >= 0.38 and line[index].y <= 0.62
			if index > 0:
				rising = rising and line[index].x > line[index - 1].x
		expect(rising, "seed %d has strictly increasing x" % seed_value)
		expect(banded, "seed %d keeps every y within 0.38 to 0.62" % seed_value)
	expect(Seam.points(9001) != Seam.points(9002), "seeds 9001 and 9002 give different lines")

	expect(Seam.reveal(0.0, false) == 0.0, "the reveal starts at 0")
	var mid: float = Seam.reveal(0.45, false)
	expect(mid > 0.0 and mid < 1.0, "the reveal is part way at 0.45 s")
	expect(Seam.reveal(0.9, false) == 1.0, "the reveal is complete at 0.9 s")
	expect(Seam.reveal(5.0, false) == 1.0, "the reveal stays complete after 5 s")
	expect(Seam.reveal(0.0, true) == 1.0, "reduce motion draws the seam in full at once")
	var previous: float = -1.0
	var monotonic: bool = true
	for step in range(21):
		var value: float = Seam.reveal(step * 0.05, false)
		monotonic = monotonic and value >= previous
		previous = value
	expect(monotonic, "the reveal never goes backwards over 0 to 1 s")

	var line: PackedVector2Array = Seam.points(9001)
	expect(Seam.partial(line, 1.0).size() == line.size(), "a partial at 1 keeps every point")
	expect(Seam.partial(line, 0.0).is_empty(), "a partial at 0 is empty")
	var half: PackedVector2Array = Seam.partial(line, 0.5)
	expect(half.size() >= 2 and half[half.size() - 1].x > 0.3 and half[half.size() - 1].x < 0.7, "a half partial ends between x 0.3 and 0.7")

	print("Dust & Gold seam: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
