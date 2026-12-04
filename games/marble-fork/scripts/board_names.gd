extends RefCounted
## Short names for the 60 boards, in four themed sets of 15 (L9, P2).

const SETS := ["Orchard", "Harbour", "Quarry", "Observatory"]
const NAMES := [
	"First Blossom", "Two Pears", "Low Branch", "Garden Gate", "Ladder Rest",
	"Windfall", "Bee Path", "Cider Press", "Pruning Day", "Quince Row",
	"Plum Shade", "Graft Knot", "Basket Turn", "Last Apple", "Orchard Wall",
	"Morning Tide", "Rope Coil", "Two Moorings", "Gull Post", "Net Loft",
	"Slipway", "Pilot Boat", "Salt Steps", "Lantern Pier", "Fog Bell",
	"Crab Pots", "Breakwater", "Harbour Light", "Ebb Turn", "Far Buoy",
	"Chalk Line", "Cut Stone", "Mason's Mark", "Iron Wedge", "Slate Stack",
	"Dust Road", "Pulley Wheel", "Quarry Pool", "Lime Kiln", "Ledge Walk",
	"Flint Seam", "Granite Face", "Plumb Bob", "Deep Bench", "Keystone",
	"Brass Dial", "Lens Cap", "North Star", "Slow Orbit", "Dome Hatch",
	"Clear Night", "Star Chart", "Twin Moons", "Meteor Drift", "Eyepiece",
	"Comet Tail", "Far Nebula", "Zenith", "Long Exposure", "Dawn Shutter",
]
const PER_SET := 15

static func name_for(index: int) -> String:
	return NAMES[posmod(index, NAMES.size())]

static func set_for(index: int) -> String:
	return SETS[clampi(floori(float(posmod(index, NAMES.size())) / PER_SET), 0, SETS.size() - 1)]
