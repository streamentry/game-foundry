extends SceneTree
## No duplicate levels (QA checklist L3). A board's key is its wall layout with each
## wall's number, taken as the smallest key over the 8 rotations and reflections of
## the square grid. Wall numbers are not interchangeable (a 3 is not a 2), so they
## are compared as they are. All 100 keys must be distinct; a clash is reported as a
## pair of level numbers and is never fixed by changing the levels here.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


## Cell p (row-major, size n) after symmetry t: 0 identity, 1-3 rotations, 4-7 reflections.
func _map(p: int, n: int, t: int) -> int:
	var r := p / n
	var c := p % n
	match t:
		0: return r * n + c
		1: return c * n + (n - 1 - r)
		2: return (n - 1 - r) * n + (n - 1 - c)
		3: return (n - 1 - c) * n + r
		4: return r * n + (n - 1 - c)
		5: return (n - 1 - r) * n + c
		6: return c * n + r
		_: return (n - 1 - c) * n + (n - 1 - r)


func _key_under(walls: Array, n: int, t: int) -> String:
	var mapped: Array = []
	for pair in walls:
		mapped.append([_map(int(pair[0]), n, t), int(pair[1])])
	mapped.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	return str(mapped)


func _canonical(level: Dictionary) -> String:
	var n: int = Rules.size_of(level)
	var best := ""
	for t in range(8):
		var key := _key_under(level["walls"], n, t)
		if t == 0 or key < best:
			best = key
	return best


func _run() -> void:
	var seen: Dictionary = {}
	for index in range(Factory.COUNT):
		var puzzle: Dictionary = Factory.make(index)
		var n: int = Rules.size_of(puzzle)
		# The symmetries used here must map a valid board onto a valid board.
		for t in range(8):
			var mapped: Array = []
			for pair in puzzle["walls"]:
				mapped.append([_map(int(pair[0]), n, t), int(pair[1])])
			var moved: Dictionary = {"size": n, "walls": mapped}
			expect(Rules.valid_level(moved), "level %d stays valid under symmetry %d" % [index + 1, t])
		var key := _canonical(puzzle)
		if seen.has(key):
			expect(false, "level %d duplicates level %d under rotation or reflection" % [index + 1, int(seen[key]) + 1])
		else:
			seen[key] = index
	expect(seen.size() == Factory.COUNT, "%d distinct canonical keys for %d levels" % [seen.size(), Factory.COUNT])
	print("Level symmetry: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
