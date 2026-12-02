extends SceneTree
## Checklist L3: no two gardens open the same under rotation or reflection.
## Each garden's opening grid is reduced to a canonical form under the eight
## symmetries of the square. Gardens whose canonical grid and numbers all match
## would play identically, so every garden must have a distinct key.

const Rules = preload("res://scripts/dust_rules.gd")
const Gardens = preload("res://scripts/gardens.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var keys: Dictionary = {}
	var canonical_grids: Dictionary = {}
	for index in range(Gardens.count()):
		var garden: Dictionary = Gardens.garden(index)
		var number: int = index + 1
		var layout: Dictionary = garden["layout"]
		var width: int = int(layout["w"])
		var height: int = int(layout["h"])
		expect(width == height, "garden %d is square (%d x %d)" % [number, width, height])

		if index == 0 or index == 35:
			_check_transforms(garden, number)

		var key: String = _key(garden)
		expect(_key(garden) == key, "garden %d key is deterministic" % number)

		var clash: int = int(keys.get(key, 0))
		expect(clash == 0, "garden %d opens the same as garden %d under rotation or reflection" % [number, clash])
		if clash == 0:
			keys[key] = number

		var canonical_key: String = "%d|%s" % [width, _canonical(_grid(Rules.board_from_layout(layout, int(garden["seed"]))))]
		canonical_grids[canonical_key] = int(canonical_grids.get(canonical_key, 0)) + 1

	expect(keys.size() == Gardens.count(), "all %d gardens have distinct keys (%d distinct)" % [Gardens.count(), keys.size()])
	print("Distinct keys: %d of %d gardens" % [keys.size(), Gardens.count()])
	print("Distinct canonical opening grids, numbers ignored (info only): %d of %d gardens" % [canonical_grids.size(), Gardens.count()])
	print("Dust & Gold symmetry: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## Key for a garden: board width, canonical grid, ageing, lock, sorted kinds and budget.
func _key(garden: Dictionary) -> String:
	var layout: Dictionary = garden["layout"]
	var board: Dictionary = Rules.board_from_layout(layout, int(garden["seed"]))
	var grid: Array = _grid(board)
	var kinds: Array = []
	for kind in layout["kinds"]:
		kinds.append(int(kind))
	kinds.sort()
	var parts: PackedStringArray = PackedStringArray()
	for kind in kinds:
		parts.append(str(kind))
	return "%d|%s|%d|%d|%s|%d" % [
		int(board["w"]),
		_canonical(grid),
		int(layout["dust_age"]),
		int(layout["lock_dust"]),
		",".join(parts),
		int(garden["placements"]),
	]


## Sanity checks on the symmetry transforms, run on a sample of gardens.
func _check_transforms(garden: Dictionary, number: int) -> void:
	var grid: Array = _grid(Rules.board_from_layout(garden["layout"], int(garden["seed"])))
	var original: String = _digits(grid)
	var multiset: String = _multiset(grid)
	for sym in range(8):
		expect(_multiset(_transform(grid, sym)) == multiset, "garden %d: symmetry %d keeps the same cells" % [number, sym])
	var rotated: Array = grid
	for _turn in range(4):
		rotated = _transform(rotated, 1)
	expect(_digits(rotated) == original, "garden %d: rotate 90 four times returns the original" % number)
	expect(_digits(_transform(_transform(grid, 4), 4)) == original, "garden %d: mirror horizontally twice returns the original" % number)
	expect(_digits(_transform(_transform(grid, 5), 5)) == original, "garden %d: mirror vertically twice returns the original" % number)


## Board cells as a square array of kinds, row by row.
func _grid(board: Dictionary) -> Array:
	var width: int = int(board["w"])
	var height: int = int(board["h"])
	var cells: Array = board["cells"]
	var grid: Array = []
	for row in range(height):
		var line: Array = []
		for col in range(width):
			line.append(int(cells[row * width + col]["kind"]))
		grid.append(line)
	return grid


## The grid under symmetry `sym` (0 identity, 1-3 rotations, 4-5 mirrors, 6-7 diagonals).
func _transform(grid: Array, sym: int) -> Array:
	var size: int = grid.size()
	var out: Array = []
	for row in range(size):
		var line: Array = []
		for col in range(size):
			var src: Array = _source(row, col, size, sym)
			line.append(grid[src[0]][src[1]])
		out.append(line)
	return out


func _source(row: int, col: int, size: int, sym: int) -> Array:
	match sym:
		0:
			return [row, col]
		1:
			return [size - 1 - col, row]
		2:
			return [size - 1 - row, size - 1 - col]
		3:
			return [col, size - 1 - row]
		4:
			return [row, size - 1 - col]
		5:
			return [size - 1 - row, col]
		6:
			return [col, row]
		_:
			return [size - 1 - col, size - 1 - row]


## Lexicographically smallest digit string over the eight symmetries.
func _canonical(grid: Array) -> String:
	var best: String = _digits(_transform(grid, 0))
	for sym in range(1, 8):
		var candidate: String = _digits(_transform(grid, sym))
		if candidate < best:
			best = candidate
	return best


func _digits(grid: Array) -> String:
	var text: String = ""
	for line in grid:
		for value in line:
			text += str(int(value))
	return text


## The cell kinds sorted, so two grids with the same cells in another order compare unequal
## only when the multiset differs. Used to confirm a transform moves cells without changing them.
func _multiset(grid: Array) -> String:
	var flat: Array = []
	for line in grid:
		for value in line:
			flat.append(int(value))
	flat.sort()
	var parts: PackedStringArray = PackedStringArray()
	for value in flat:
		parts.append(str(value))
	return ",".join(parts)
