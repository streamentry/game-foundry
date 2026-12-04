extends RefCounted

const NAMES = [
	"Harbour Steps",
	"Lantern Quay",
	"Mill Lane",
	"Orchard Gate",
	"Kettle Row",
	"Bramble Hill",
	"Copper Wharf",
	"Willow Close",
	"Tallow Yard",
	"Foxglove Walk",
	"Saltmarsh Road",
	"Pebble Cove",
	"Juniper Way",
	"Thimble Court",
	"Morrow Bridge",
	"Quarry Hollow",
	"Heron Point",
	"Larkspur Mews",
	"Brewhouse End",
	"Chapel Green",
	"Ferry Landing",
	"Cobble Terrace",
	"Harrow Crescent",
	"Sparrow Lock",
	"Anchor Street",
	"Linden Rise",
	"Driftwood Pier",
	"Plum Orchard",
]

static func name_for(id: int) -> String:
	if id >= 1 and id <= NAMES.size():
		return NAMES[id-1]
	return "Postcard %d" % id
