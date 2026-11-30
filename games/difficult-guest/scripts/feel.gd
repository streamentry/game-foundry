extends RefCounted
## Pure motion helpers for the stall board: an ease-out curve and a glide between two values.
## Static only, no scene and no timers; the caller owns the clock.

const GLIDE_TIME: float = 0.25


## Cubic ease-out. t is clamped to [0, 1]: exactly 0 at t <= 0, exactly 1 at t >= 1, and 1 for non-finite t.
static func ease_out(t: float) -> float:
	if not is_finite(t):
		return 1.0
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	var inv: float = 1.0 - t
	return 1.0 - inv * inv * inv


## Moves from `from` toward `to` along ease_out(t). Returns exactly `to` once t reaches 1.
static func glide(from: float, to: float, t: float) -> float:
	var eased: float = ease_out(t)
	if eased >= 1.0:
		return to
	return from + (to - from) * eased
