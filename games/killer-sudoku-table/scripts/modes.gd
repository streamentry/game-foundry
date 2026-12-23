extends RefCounted
## The three kinds of board in the game and where each gets its boards.
##   cages  the original Killer Sudoku journey (journey.gd)
##   dots   data/dots.json, then endless boards
##   ops    data/operators.json, then endless boards
## Baked Dots and Operators boards: 18 Easy, 18 Medium, 24 Hard, gentler to harder in each tier
## (dev/bake_modes.gd, dev/pick_modes.py). Board 61 and up alternate Hard and Medium.

const R = preload("res://scripts/rules.gd")
const J = preload("res://scripts/journey.gd")
const L = preload("res://scripts/logic.gd")
const C = preload("res://scripts/clues.gd")
const CL = preload("res://scripts/clue_logic.gd")
const CG = preload("res://scripts/clue_generator.gd")
const I18n = preload("res://scripts/i18n.gd")

const IDS := ["cages", "dots", "ops"]
const NAMES := {"cages": "Cages", "dots": "Dots", "ops": "Operators"}
## Status lines for a first visit; each number the player puts in moves to the next one.
const TIPS := {"dots": ["White: one apart. Black: one is double.", "No dot: neither rule is true."],
	"ops": ["Each group makes its corner number with its sign."]}
const PATHS := {"dots": "res://data/dots.json", "ops": "res://data/operators.json"}
const COUNT := 60
const TOTAL := 180
const TIER_ENDS := [18, 36, 60]
const SEED := 9000

static var _baked := {}
static var _extra := {}


static func name_of(mode: String) -> String:
	return I18n.t(NAMES[mode])


static func baked(mode: String) -> Array:
	if mode == "cages":
		return J.baked()
	if not _baked.has(mode):
		var out: Array = []
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATHS[mode]))
		if raw is Array:
			for e in raw:
				var p := from_entry(mode, e)
				if not p.is_empty():
					out.append(p)
		_baked[mode] = out
	return _baked[mode]


static func from_entry(mode: String, e: Dictionary) -> Dictionary:
	var sol: Array = []
	for ch in str(e.get("sol", "")):
		sol.append(int(ch))
	if sol.size() != R.CELLS:
		return {}
	var p := {}
	if mode == "dots":
		p = C.dots_puzzle(sol, (e["given"] as Array).map(func(v: Variant) -> int: return int(v)), int(e["d"]), int(e["seed"]))
	else:
		p = {"mode": "ops", "givens": [], "ops": (e["ops"] as Array).duplicate(), "solution": sol, "diff": int(e["d"]), "seed": int(e["seed"]),
			"cage": (e["cage"] as Array).map(func(v: Variant) -> int: return int(v)), "sums": (e["sums"] as Array).map(func(v: Variant) -> int: return int(v))}
	return p if C.valid(p) else {}


static func puzzle(mode: String, n: int) -> Dictionary:
	if mode == "cages":
		return J.puzzle(n)
	var list := baked(mode)
	if n >= 1 and n <= list.size():
		return list[n - 1].duplicate(true)
	if list.is_empty():
		return {}
	var key := "%s-%d" % [mode, n]
	if not _extra.has(key):
		var p := CG.make(mode, SEED + n, diff_of(mode, n))
		_extra[key] = p if not p.is_empty() else list[TIER_ENDS[diff_of(mode, n) - 1] + n % 18]
	return _extra[key].duplicate(true)


static func diff_of(mode: String, n: int) -> int:
	if mode == "cages":
		return J.diff_of(n)
	for t in 3:
		if n <= TIER_ENDS[t]:
			return t
	return 1 + n % 2


static func diff_name(mode: String, n: int) -> String:
	return I18n.t(R.DIFFS[diff_of(mode, n)])


static func label(mode: String, n: int) -> String:
	return I18n.t("Board %d · %s") % [n, diff_name(mode, n)]


## Milestone key of a baked board. The cages keep the key they always had.
static func badge_key(mode: String, n: int) -> String:
	return ("board-%d" if mode == "cages" else mode + "-%d") % n


static func step(p: Dictionary, vals: Array) -> Dictionary:
	return CL.step(p, vals, 2) if p.has("mode") else L.step(p, vals, 2)


static func candidates(p: Dictionary, vals: Array) -> PackedInt32Array:
	return CL.candidates(p, vals) if p.has("mode") else L.candidates(p, vals)


## The corner text of a cage: "17", or "24×" with a sign.
static func corner(p: Dictionary, cell: int) -> String:
	var k := int(p["cage"][cell])
	return C.cage_text(p["ops"][k], int(p["sums"][k])) if p.has("ops") else str(int(p["sums"][k]))
