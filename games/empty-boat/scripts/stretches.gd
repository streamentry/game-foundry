extends RefCounted
## Deterministic stretch generator. Index 0 to COUNT-1 always gives the same river.
## Difficulty rises with the index: more boats, wider and faster cut-across swings,
## narrower water, more bends, and shorter calm water. Configs are cached and read-only.

const COUNT: int = 60
const WORLD_WIDTH: float = 100.0
const END_PAD: float = 40.0
const CALM_CLEARANCE: float = 50.0
const SEED_BASE: int = 9100
const SEED_STEP: int = 7919

static var _cache: Dictionary = {}


static func clamp_index(index: int) -> int:
	return clampi(index, 0, COUNT - 1)


static func difficulty(index: int) -> float:
	return float(clamp_index(index)) / float(COUNT - 1)


## Read-only stretch config. Callers must not mutate the returned dictionary.
static func config(index: int) -> Dictionary:
	var i: int = clamp_index(index)
	if not _cache.has(i):
		_cache[i] = _build(i)
	return _cache[i]


## Left and right bank in world x at a world y (distance along the stretch).
static func bank(cfg: Dictionary, y: float) -> Vector2:
	var centre: float = WORLD_WIDTH * 0.5 + float(cfg["bend_amp"]) * sin(float(cfg["bend_freq"]) * y + float(cfg["bend_phase"]))
	var half: float = float(cfg["width"]) * 0.5
	return Vector2(centre - half, centre + half)


## Calm water comes first, before any traffic, so a player can let go while it is safe.
## Traffic starts after it; the stretch length follows from the number of boats.
static func _build(index: int) -> Dictionary:
	var d: float = difficulty(index)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED_BASE + index * SEED_STEP
	var width: float = WORLD_WIDTH - 26.0 * d * rng.randf_range(0.6, 1.0)
	var bend_factor: float = clampf(0.9 * d + rng.randf_range(-0.15, 0.15), 0.0, 1.0)
	var calm_lo: float = rng.randf_range(60.0, 110.0)
	var calm_len: float = 260.0 - 130.0 * d + rng.randf_range(-15.0, 15.0)
	var calm_hi: float = calm_lo + calm_len
	var count: int = 24 + int(round(20.0 * d)) + rng.randi_range(0, 4)
	var amp_lo: float = 6.0 + 4.0 * d
	var amp_hi: float = 14.0 + 8.0 * d
	var freq_lo: float = 0.55 + 0.25 * d
	var freq_hi: float = 1.0 + 0.45 * d
	var first_y: float = calm_hi + CALM_CLEARANCE
	var spacing: float = 20.0 + 10.0 * d
	var length: float = first_y + spacing * float(count) + END_PAD
	var boats: Array = []
	for n in range(count):
		var y: float = first_y + spacing * (float(n) + 0.5) + rng.randf_range(-0.35, 0.35) * spacing
		boats.append({
			"y": y,
			"cx": rng.randf_range(20.0, 80.0),
			"amp": rng.randf_range(amp_lo, amp_hi),
			"freq": rng.randf_range(freq_lo, freq_hi),
			"phase": rng.randf_range(0.0, TAU),
			"r": rng.randf_range(2.0, 3.5),
		})
	return {
		"index": index,
		"difficulty": d,
		"length": length,
		"width": width,
		"bend_amp": (WORLD_WIDTH - width) * 0.5 * bend_factor,
		"bend_freq": rng.randf_range(0.004, 0.008) * (1.0 + d),
		"bend_phase": rng.randf_range(0.0, TAU),
		"calm": [calm_lo, calm_hi],
		"boats": boats,
	}


