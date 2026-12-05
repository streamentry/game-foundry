extends RefCounted
## Clear bloom: three rings that spread from the kite when a course is finished.
## Pure: the caller passes elapsed seconds since the clear. Reduce motion gets one still frame.

const DURATION: float = 0.9
const RING_COUNT: int = 3
const RING_DELAY: float = 0.12
const START_RADIUS: float = 18.0
const STEP_RADIUS: float = 24.0   # ring i ends at START_RADIUS + STEP_RADIUS * (i + 1)
const STILL_ALPHA: float = 0.6


## Array of Dictionary {"radius": float, "alpha": float}, always RING_COUNT entries.
static func rings(elapsed: float, still: bool) -> Array:
	var out: Array = []
	var t: float = maxf(elapsed, 0.0)
	var span: float = DURATION - float(RING_COUNT - 1) * RING_DELAY
	for i in range(RING_COUNT):
		var end_radius: float = START_RADIUS + STEP_RADIUS * float(i + 1)
		if still:
			out.append({"radius": end_radius, "alpha": STILL_ALPHA})
			continue
		var start: float = float(i) * RING_DELAY
		if t < start:
			out.append({"radius": START_RADIUS, "alpha": 0.0})
			continue
		var p: float = clampf((t - start) / span, 0.0, 1.0)
		out.append({
			"radius": START_RADIUS + STEP_RADIUS * float(i + 1) * ease_out(p),
			"alpha": 1.0 - p,
		})
	return out


static func done(elapsed: float, still: bool) -> bool:
	return still or elapsed >= DURATION


## Cubic ease-out on x clamped to [0, 1].
static func ease_out(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)
