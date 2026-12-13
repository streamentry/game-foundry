extends RefCounted
## The built-in journey: 36 baked boards (12 Easy, 12 Medium, 12 Hard, each tier ordered
## from gentler to harder) from data/journey.json, then endless extra boards from the
## seeded generator. Baked boards are produced by dev/bake.gd and re-proved unique by
## tests/test_rules.gd.

const R = preload("res://scripts/rules.gd")
const G = preload("res://scripts/generator.gd")

const PATH := "res://data/journey.json"
const PER_TIER := 12
const COUNT := 36

static var _baked: Array = []
static var _extra := {}


static func baked() -> Array:
	if _baked.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if raw is Array:
			for e in raw:
				var p := from_entry(e)
				if not p.is_empty():
					_baked.append(p)
	return _baked


static func from_entry(e: Variant) -> Dictionary:
	if not e is Dictionary:
		return {}
	var sol: Array = []
	for ch in str(e.get("sol", "")):
		sol.append(int(ch))
	var cage: Array = []
	for v in e.get("cage", []):
		cage.append(int(v))
	var sums: Array = []
	for v in e.get("sums", []):
		sums.append(int(v))
	var p := {"cage": cage, "sums": sums, "solution": sol, "diff": clampi(int(e.get("d", 0)), 0, 2), "seed": int(e.get("seed", 0))}
	return p if R.valid_puzzle(p) else {}


static func diff_of(n: int) -> int:
	if n <= COUNT:
		return clampi((n - 1) / PER_TIER, 0, 2)
	return 1 + n % 2


static func diff_name(n: int) -> String:
	return R.DIFFS[diff_of(n)]


## Board `n` (1-based). Boards past the journey come from the generator, with the baked
## hard boards as a fallback if it ever returns nothing.
static func puzzle(n: int) -> Dictionary:
	var list := baked()
	if n >= 1 and n <= list.size():
		return list[n - 1].duplicate(true)
	if list.is_empty():
		return {}
	if not _extra.has(n):
		var p := G.generate(9000 + n, diff_of(n), 0.5)
		if p.is_empty():
			p = list[COUNT - 1 - (n % PER_TIER)].duplicate(true)
		_extra[n] = p
	return (_extra[n] as Dictionary).duplicate(true)


static func label(n: int) -> String:
	return "Board %d · %s" % [n, diff_name(n)]
