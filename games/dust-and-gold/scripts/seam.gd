extends RefCounted
## Pure geometry for the gold seam card shown when a garden is passed. No Node, no clock:
## the board passes in elapsed time and draws what comes back. Points live in unit space
## (x 0..1 left to right, y around 0.5); the board maps them into the card.

const DRAW_SECONDS: float = 0.9
const JAG: float = 0.12


## A jagged line across the unit square, deterministic for a seed. Same seed, same line.
static func points(seed_value: int, steps: int = 9) -> PackedVector2Array:
	var count: int = maxi(steps, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out := PackedVector2Array()
	for index in range(count + 1):
		var x: float = float(index) / float(count)
		var y: float = 0.5
		if index != 0 and index != count:
			y = 0.5 + rng.randf_range(-JAG, JAG)
		out.append(Vector2(x, y))
	return out


## Ease-out cubic progress of the reveal, 0 at the start and exactly 1 when done.
static func reveal(elapsed: float, reduce_motion: bool) -> float:
	if reduce_motion:
		return 1.0
	var t: float = clampf(elapsed / DRAW_SECONDS, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)


## The polyline cut at `amount` (0..1) of its total length, ending on an interpolated point.
static func partial(line: PackedVector2Array, amount: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if line.is_empty() or amount <= 0.0:
		return out
	if amount >= 1.0:
		return line
	var total: float = 0.0
	for index in range(line.size() - 1):
		total += line[index].distance_to(line[index + 1])
	var target: float = total * amount
	var walked: float = 0.0
	out.append(line[0])
	for index in range(line.size() - 1):
		var a: Vector2 = line[index]
		var b: Vector2 = line[index + 1]
		var length: float = a.distance_to(b)
		if walked + length >= target:
			var t: float = (target - walked) / length if length > 0.0 else 0.0
			out.append(a.lerp(b, t))
			return out
		out.append(b)
		walked += length
	return out
