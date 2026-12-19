extends RefCounted
## Spades Table last-trick record: the four cards of the trick just collected, the
## seat that played each card in play order, and the seat that won it. Saved with
## the hand. Anything malformed loads as "no trick yet" and the hand still resumes.


## The record for a finished trick. Play order runs from the leader clockwise.
static func make(cards: Array, leader: int, winner: int) -> Dictionary:
	var seats: Array = []
	for i in cards.size():
		seats.append((leader + i) % 4)
	return {"cards": cards.duplicate(), "seats": seats, "winner": winner}


static func valid(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	var cards: Variant = _ints(v.get("cards"), 0, 51)
	var seats: Variant = _ints(v.get("seats"), 0, 3)
	var winner: Variant = _int_in(v.get("winner"), 0, 3)
	if not (cards is Array) or not (seats is Array) or winner == null:
		return {}
	if cards.size() != 4 or seats.size() != 4 or not (int(winner) in seats):
		return {}
	var distinct := {}
	for s in seats:
		distinct[s] = true
	if distinct.size() != 4:
		return {}
	return {"cards": cards, "seats": seats, "winner": int(winner)}


static func _int_in(v: Variant, lo: int, hi: int) -> Variant:
	if not (v is int or v is float):
		return null
	var f := float(v)
	if f != floorf(f) or f < lo or f > hi:
		return null
	return int(f)


static func _ints(v: Variant, lo: int, hi: int) -> Variant:
	if not (v is Array):
		return null
	var out: Array = []
	for x in v:
		var n: Variant = _int_in(x, lo, hi)
		if n == null:
			return null
		out.append(n)
	return out
