extends RefCounted
## Parlor records: best opening meld and best deal total. Pure and non-mutating.

const MAX_RECORD := 100000
const KEY_MELD := "best_meld"
const KEY_DEAL := "best_deal"


static func empty() -> Dictionary:
	return {KEY_MELD: 0, KEY_DEAL: 0}


static func from_save(s: Dictionary) -> Dictionary:
	return {
		KEY_MELD: _read_record(s.get(KEY_MELD, 0)),
		KEY_DEAL: _read_record(s.get(KEY_DEAL, 0)),
	}


static func update(best: Dictionary, meld: int, total: int) -> Dictionary:
	var prev_meld: int = int(best.get(KEY_MELD, 0))
	var prev_deal: int = int(best.get(KEY_DEAL, 0))
	return {
		KEY_MELD: maxi(prev_meld, meld),
		KEY_DEAL: maxi(prev_deal, total),
		"new_meld": meld > prev_meld and meld > 0,
		"new_deal": total > prev_deal and total > 0,
	}


static func line(best: Dictionary) -> String:
	var meld: int = int(best.get(KEY_MELD, 0))
	var deal: int = int(best.get(KEY_DEAL, 0))
	if meld == 0 and deal == 0:
		return ""
	return "Best meld %d · Best deal %d" % [meld, deal]


static func news(rec: Dictionary) -> String:
	var new_meld: bool = bool(rec.get("new_meld", false))
	var new_deal: bool = bool(rec.get("new_deal", false))
	if new_meld and new_deal:
		return "New best meld and best deal."
	if new_meld:
		return "New best meld."
	if new_deal:
		return "New best deal."
	return ""


static func _read_record(v: Variant) -> int:
	var n: int = 0
	if typeof(v) == TYPE_INT:
		n = v
	elif typeof(v) == TYPE_FLOAT and is_finite(v) and v == floor(v):
		n = int(clampf(v, 0.0, float(MAX_RECORD)))
	return clampi(n, 0, MAX_RECORD)
