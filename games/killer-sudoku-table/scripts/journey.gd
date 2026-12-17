extends RefCounted
## The built-in journey: 60 baked boards from data/journey.json. Boards 1-36 are three tiers of
## 12 (Easy, Medium, Hard), each ordered from gentler to harder. Boards 37-60 alternate Medium
## and Hard (1 + n % 2) and are the boards the runtime already dealt from seed 9000 + n, so
## saved progress still matches them. Boards 61 and up come from the seeded generator.
## Baked boards come from dev/bake.gd (boards 1-36) and dev/bake_extra.gd (boards 37-60), and
## are re-proved unique by tests/test_rules.gd and tests/test_levels.gd.

const R = preload("res://scripts/rules.gd")
const G = preload("res://scripts/generator.gd")
const I18n = preload("res://scripts/i18n.gd")

const PATH := "res://data/journey.json"
const PER_TIER := 12
const COUNT := 60
## Boards up to this number follow the three tiers of PER_TIER; later baked boards alternate.
const TIERED := 36

const DAILY_SEED := 700000
## Today's board is a Medium board dealt from a seed hashed from its date (see daily()).

static var _baked: Array = []
static var _extra := {}
static var _daily := {}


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
	if n <= TIERED:
		return clampi((n - 1) / PER_TIER, 0, 2)
	return 1 + n % 2


static func diff_name(n: int) -> String:
	return I18n.t(R.DIFFS[diff_of(n)])


## Board `n` (1-based). Boards past the journey come from the generator, with a baked
## Hard board (indexes 24..35, tier 3 of the journey) as a fallback if it ever returns nothing.
static func puzzle(n: int) -> Dictionary:
	var list := baked()
	if n >= 1 and n <= list.size():
		return list[n - 1].duplicate(true)
	if list.is_empty():
		return {}
	if not _extra.has(n):
		var p := G.generate(9000 + n, diff_of(n), 0.5)
		if p.is_empty():
			p = list[2 * PER_TIER + (n % PER_TIER)].duplicate(true)
		_extra[n] = p
	return (_extra[n] as Dictionary).duplicate(true)


## Today's shared board for a local date ("YYYY-MM-DD"). The same date always gives the same
## board, on every device: a Medium board from the generator, seeded by a hash of the date text
## (a fixed polynomial over the bytes, so it does not vary by platform). Falls back to a baked
## Medium board if the generator ever returns nothing.
static func daily(date_key: String) -> Dictionary:
	if not _daily.has(date_key):
		var h := _date_hash(date_key)
		var p := G.generate(DAILY_SEED + h, 1, 0.5)
		if p.is_empty():
			var list := baked()
			if list.is_empty():
				return {}
			p = list[PER_TIER + h % PER_TIER].duplicate(true)
		_daily[date_key] = p
	return (_daily[date_key] as Dictionary).duplicate(true)


static func _date_hash(text: String) -> int:
	var h := 0
	for b in text.to_utf8_buffer():
		h = (h * 31 + int(b)) % 1000000007
	return h


static func label(n: int) -> String:
	return I18n.t("Board %d · %s") % [n, diff_name(n)]
