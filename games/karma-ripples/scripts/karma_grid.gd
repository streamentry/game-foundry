extends RefCounted
## Grid geometry for Ripples (MM-007): cells, neighbours and occupancy. Pure.

const SIZE: int = 7
const NOWHERE: Vector2i = Vector2i(-99, -99)
const NEIGHBOURS: Array = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]


static func move_to(p: Dictionary, cell: Vector2i) -> void:
	p["pos"] = [cell.x, cell.y]

static func cell_of(p: Dictionary) -> Vector2i:
	return Vector2i(int(p["pos"][0]), int(p["pos"][1]))

static func index_at(s: Dictionary, cell: Vector2i) -> int:
	var people: Array = s["villagers"]
	for j in range(people.size()):
		if cell_of(people[j]) == cell:
			return j
	return -1

static func is_wall(s: Dictionary, cell: Vector2i) -> bool:
	for w in s["walls"]:
		if Vector2i(int(w[0]), int(w[1])) == cell:
			return true
	return false

static func is_free(s: Dictionary, cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= SIZE or cell.y >= SIZE:
		return false
	return not is_wall(s, cell) and index_at(s, cell) == -1

static func free_near(s: Dictionary, cell: Vector2i) -> Vector2i:
	for offset in NEIGHBOURS:
		var candidate: Vector2i = cell + offset
		if is_free(s, candidate):
			return candidate
	return NOWHERE

static func toward(here: Vector2i, there: Vector2i) -> Vector2i:
	if here.x != there.x:
		return here + Vector2i(signi(there.x - here.x), 0)
	return here + Vector2i(0, signi(there.y - here.y))

static func distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
