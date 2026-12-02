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
## Stretches 1 to 5 are the opening. The first boat waits EARLY_LEAD units of empty river and
## a bump costs EARLY_BUMP_SCALE of full price, so a newcomer has time to notice that letting go
## is the way through. Stretch 6 on uses the full bump cost and no lead.
const EARLY_COUNT: int = 5
const EARLY_BUMP_SCALE: float = 0.6
const EARLY_LEAD: float = 300.0

## Five reaches of twelve stretches. Names are labels only; they do not change any river.
const REACH_SIZE: int = 12
const REACHES: Array = ["Reed Shallows", "Mill Reach", "Willow Bends", "Stone Narrows", "Salt Estuary"]
const NAMES: Array = [
	"Reed Bank", "Sedge Run", "Duckweed Bay", "Frog Pool", "Egret Bend", "Shallow Ford",
	"Cattail Cove", "Mud Flats", "Otter Spit", "Lily Pads", "Marsh Gate", "Rush Hollow",
	"Weir Head", "Mill Race", "Wheel Pool", "Sluice Lane", "Hop Yard", "Chapel Steps",
	"Barge Wharf", "Tannery Row", "Millstone Bend", "Bridge End", "Mill Pond", "Dye Works",
	"Willow Bend", "Osier Bank", "Alder Turn", "Kingfisher Bend", "Swallow Curve", "Poplar Row",
	"Dappled Run", "Hollow Oak", "Long Meander", "Cress Bank", "Thrush Turn", "Wren Curve",
	"Gorge Mouth", "Slate Fall", "Granite Step", "Boulder Run", "Pinch Point", "Flint Gate",
	"Crag Back", "Chute Rock", "Basalt Race", "Ridge Gate", "Narrow Gorge", "Sheer Wall",
	"Salt Marsh", "Brine Flats", "Oyster Bar", "Gull Point", "Mudlark Bay", "Sand Bar",
	"Samphire Bay", "Sea Wrack", "Dune Cut", "Kelp Bank", "Ebb Channel", "Open Sea",
]

static var _cache: Dictionary = {}


static func clamp_index(index: int) -> int:
	return clampi(index, 0, COUNT - 1)


## Which reach (0 to 4) a stretch belongs to.
static func reach_of(index: int) -> int:
	return clamp_index(index) / REACH_SIZE


static func reach_name(index: int) -> String:
	return REACHES[reach_of(index)]


static func name_of(index: int) -> String:
	return NAMES[clamp_index(index)]


## True on the last stretch of each reach (stretch 12, 24, 36, 48 and 60 in player numbering).
static func is_reach_end(index: int) -> bool:
	return (clamp_index(index) + 1) % REACH_SIZE == 0


## Player-facing title, for example "Stretch 13 · Weir Head".
static func title_of(index: int) -> String:
	return "Stretch %d · %s" % [index + 1, name_of(index)]


## Multiplier on the Fluster a bump adds for this stretch (1.0 is full cost).
static func bump_scale(index: int) -> float:
	return EARLY_BUMP_SCALE if clamp_index(index) < EARLY_COUNT else 1.0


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
	var early: bool = index < EARLY_COUNT
	var first_y: float = calm_hi + CALM_CLEARANCE + (EARLY_LEAD if early else 0.0)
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
		"bump_scale": bump_scale(index),
		"boats": boats,
	}


