extends RefCounted
## The computer opponent: simple and readable. It plays its heaviest tile, but plays
## a double early (while it still holds more than three tiles) because doubles are hard
## to place later. Of two equal choices it prefers the end whose number it holds more of.
## It plays from its own hand and the open ends; it never reads your tiles.

const R = preload("res://scripts/rules.gd")


## The open number that would show after tile t goes on `end` (-1 if the chain is empty).
static func shows_after(st: Dictionary, t: int, end: String) -> int:
	var e := R.ends(st)
	if e["l"] < 0:
		return R.high(t) if end == "r" else R.low(t)
	var v: int = e[end]
	return R.high(t) if R.low(t) == v else R.low(t)


static func _score(st: Dictionary, who: int, p: Dictionary) -> int:
	var t: int = p["tile"]
	var hand: Array = st["hands"][who]
	var s := R.pips(t) * 10
	if R.is_double(t) and hand.size() > 3:
		s += 120
	var keep := shows_after(st, t, p["end"])
	for o in hand:
		if o != t and (R.low(o) == keep or R.high(o) == keep):
			s += 1
	return s


## The best legal play {"tile", "end"}, or {} if there is none.
static func choose(st: Dictionary, who: int) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -1
	for p in R.legal_plays(st, who):
		var s := _score(st, who, p)
		if s > best_score:
			best_score = s
			best = p
	return best


## A play for hints, with one plain sentence saying why.
static func hint(st: Dictionary, who: int) -> Dictionary:
	var p := choose(st, who)
	if p.is_empty():
		var e := R.ends(st)
		if R.can_draw(st, who):
			return {"kind": "draw", "why": "Nothing fits the %d or the %d. Draw from the boneyard." % [e["l"], e["r"]]}
		return {"kind": "pass", "why": "Nothing fits the %d or the %d, and the boneyard is empty. Pass." % [e["l"], e["r"]]}
	var t: int = p["tile"]
	var e2 := R.ends(st)
	var why := ""
	if e2["l"] < 0:
		why = "Lead with the %s: your heaviest %s." % [R.name_of(t), "double" if R.is_double(t) else "tile"]
	elif R.is_double(t) and (st["hands"][who] as Array).size() > 3:
		why = "Play the %s now: doubles are hard to place later." % R.name_of(t)
	else:
		var v: int = e2[p["end"]]
		why = "Play the %s: it matches the %d and gets rid of the most pips." % [R.name_of(t), v]
	return {"kind": "play", "tile": t, "end": p["end"], "why": why}
