extends RefCounted
## Screen reader text for the board. Pure functions over the board dictionary.
## Giants are described once, on their top-left cell; the other cells they cover
## say they are part of that Giant.

const Codes = preload("res://scripts/codes.gd")
const Giants = preload("res://scripts/giants.gd")


## One accessible name per cell, in reading order (25 entries).
static func cell_names(st: Dictionary) -> Array:
	var out: Array = []
	var owners: Dictionary = Giants.occupancy(st["giants"])
	for i in range(Codes.CELLS):
		out.append(cell_name(st, i, owners))
	return out


static func cell_name(st: Dictionary, index: int, owners: Dictionary) -> String:
	var r: int = index / Codes.SIZE
	var c: int = index % Codes.SIZE
	var where: String = "Row %d, column %d" % [r + 1, c + 1]
	if owners.has(index):
		var g: Dictionary = (st["giants"] as Array)[int(owners[index])]
		if int(g["r"]) == r and int(g["c"]) == c:
			return "%s: %s" % [where, giant_name(g)]
		return "%s: part of %s" % [where, giant_title(g)]
	var code: int = int((st["cells"] as Array)[index])
	if code == Codes.EMPTY:
		return where + ": empty"
	if code == Codes.RUBBLE:
		return where + ": Rubble"
	return "%s: %s, tier %d" % [where, String(Codes.NAMES[code]), code]


static func giant_title(g: Dictionary) -> String:
	return "Wild Giant" if bool(g["wild"]) else "Your Giant"


## Example: "Your Giant, power 4, rows 2-3, columns 1-2".
static func giant_name(g: Dictionary) -> String:
	var r0: int = int(g["r"])
	var c0: int = int(g["c"])
	return "%s, power %d, rows %d-%d, columns %d-%d" % [giant_title(g), int(g["power"]),
		r0 + 1, r0 + 2, c0 + 1, c0 + 2]
