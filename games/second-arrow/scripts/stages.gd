extends RefCounted
## Sixty stages for The Second Arrow, each a pure function of its index. Stage i
## always has the same seed and settings, so a stage is the same puzzle every time.
## Early stages are gentle; later stages add waves, faster Normal arrows and
## shorter gaps. Slow pace uses the same stage with its fixed slow drift. The
## spawn bonus stays 0: a bonus of one more Second Arrow per landing made careful
## Normal play lose on most late stages in simulation, so difficulty comes from
## speed, gaps and waves instead.

const STAGE_COUNT: int = 60
const BASE_SEED: int = 4099
const BUCKET_SIZE: int = 10

## Original calm landscape and weather names, one per stage, in stage order.
const NAMES: PackedStringArray = [
	"Low Cloud", "Quiet Ledge", "Slate Morning", "Pale Ridge", "Still Water",
	"Soft Rain", "Long Shadow", "Clear Sky", "Grey Harbor", "Amber Field",
	"Open Moor", "Windy Bend", "Misty Glade", "Silver Creek", "Hollow Pass",
	"Early Frost", "Late Orchard", "Calm Cove", "Fair Weather", "Dusk Meadow",
	"Mossy Stone", "Cold Front", "Bright Shore", "Thin Light", "Wide Lane",
	"Tall Grass", "Fern Hollow", "Pond Edge", "Dune Path", "Heath Crest",
	"Reed Bank", "Gorge View", "Marsh Light", "Bluff Top", "Spire Hill",
	"Mild Dawn", "Sleet Valley", "Harvest Lane", "Copper Dusk", "Peat Bog",
	"Lark Field", "Kestrel Ridge", "Juniper Slope", "Willow Bend", "Heron Bay",
	"Cedar Ridge", "Storm Break", "Morning Mist", "Granite Step", "Ember Glen",
	"Salt Marsh", "River Mouth", "Autumn Rise", "Cloud Bank", "North Glen",
	"Oak Terrace", "Ash Crossing", "Frost Ledge", "Quarry Pool", "Evening Tide",
]


static func clamp_index(index: int) -> int:
	return clampi(index, 1, STAGE_COUNT)


## The stage's display name, for example "Low Cloud".
static func stage_name(index: int) -> String:
	return NAMES[clamp_index(index) - 1]


static func stage(index: int) -> Dictionary:
	var i: int = clamp_index(index)
	var t: float = float(i - 1) / float(STAGE_COUNT - 1)
	return {
		"index": i,
		"seed": BASE_SEED + i * 7919,
		"bucket": bucket(i),
		"config": {
			"waves": 6 + int((i - 1) / 5.0),
			"gap_scale": 1.0 - 0.1 * t,
			"speed_scale": 0.9 + 0.4 * t,
			"spawn_bonus": 0,
			"curve_chance": 0.15 + 0.25 * t,
			"wobble_chance": 0.15 + 0.25 * t,
		},
	}


## Ten-stage bucket, 0 to 4, for the difficulty table.
static func bucket(index: int) -> int:
	return int((clamp_index(index) - 1) / float(BUCKET_SIZE))


static func bucket_label(bucket_index: int) -> String:
	var low: int = bucket_index * BUCKET_SIZE + 1
	return "%d-%d" % [low, low + BUCKET_SIZE - 1]


static func bucket_count() -> int:
	return int(ceilf(float(STAGE_COUNT) / float(BUCKET_SIZE)))
