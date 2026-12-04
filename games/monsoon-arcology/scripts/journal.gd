extends RefCounted
## Growth journal: the move on which each growth stage was first reached. Pure, no Node access.
## Keys are tier strings "1".."11". The value is the move number of the first reach, or 0 for
## a stage grown before the journal existed.

const TOP_TIER: int = 11
const MAX_MOVE: int = 10000000
const NOT_GROWN: String = "Not grown yet"
const BEFORE_JOURNAL: String = "Already grown"


## Stages 1..best_tier marked as grown before the journal began (move 0).
static func seeded(best_tier: int) -> Dictionary:
	var out: Dictionary = {}
	for tier in range(1, mini(best_tier, TOP_TIER) + 1):
		out[str(tier)] = 0
	return out


## A new journal: every stage 1..max_tier not yet present is set to `moves`. Never removes or lowers an entry.
static func record(journal: Dictionary, max_tier: int, moves: int) -> Dictionary:
	var out: Dictionary = journal.duplicate(true)
	for tier in range(1, mini(max_tier, TOP_TIER) + 1):
		var key: String = str(tier)
		if not out.has(key):
			out[key] = moves
	return out


## Tiers present in `after` but not in `before`, sorted ascending.
static func newly_reached(before: Dictionary, after: Dictionary) -> Array:
	var out: Array = []
	for key in after.keys():
		if not before.has(key) and str(key).is_valid_int():
			out.append(int(str(key)))
	out.sort()
	return out


## Untrusted input made safe: keeps only valid tier keys with whole move values, then adds
## the seeded stages up to best_tier for any tier still missing. Never fails.
static func cleaned(raw: Variant, best_tier: int) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return seeded(best_tier)
	var source: Dictionary = raw
	var out: Dictionary = {}
	for key in source.keys():
		var key_text: String = str(key)
		if not _is_tier_key(key_text) or not _is_move(source[key]):
			continue
		out[key_text] = int(source[key])
	var seed_map: Dictionary = seeded(best_tier)
	for key in seed_map.keys():
		if not out.has(key):
			out[key] = seed_map[key]
	return out


## One journal line for the screen and the screen reader.
static func line(tier: int, journal: Dictionary) -> String:
	var key: String = str(tier)
	if not journal.has(key):
		return NOT_GROWN
	var move: int = int(journal[key])
	if move == 0:
		return BEFORE_JOURNAL
	return "First grown on move %d" % move


static func _is_tier_key(key_text: String) -> bool:
	if not key_text.is_valid_int():
		return false
	var tier: int = int(key_text)
	return str(tier) == key_text and tier >= 1 and tier <= TOP_TIER


static func _is_move(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var n: float = float(value)
	return is_finite(n) and floorf(n) == n and n >= 0.0 and n <= float(MAX_MOVE)
