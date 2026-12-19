extends RefCounted
## Checks for saved numbers, lists and hands. Anything doubtful is refused, so a damaged
## save never breaks play: main.gd then deals a fresh hand. Pure functions, no state.


static func is_num(v: Variant) -> bool:
	return v is int or v is float


static func int_in(v: Variant, lo: int, hi: int) -> Variant:
	if not is_num(v):
		return null
	var f := float(v)
	if f != floorf(f) or f < lo or f > hi:
		return null
	return int(f)


## True when the turn, bids and cards agree with the phase: bids run from the leader on,
## a play turn follows the cards in the trick, and a full trick waits on its last seat.
static func fits_phase(ph: String, ld: int, tn: int, bid_list: Array, hand_list: Array, tr: Array, sn: Array) -> bool:
	var made := 0
	for b in bid_list:
		if int(b) >= 0:
			made += 1
	var in_hands := 0
	for cl in hand_list:
		in_hands += cl.size()
	for c in tr:
		if not c in sn:
			return false
	if in_hands + sn.size() != 52:
		return false
	if ph == "bid":
		if made >= 4 or not tr.is_empty() or not sn.is_empty():
			return false
		for i in 4:
			if (int(bid_list[(ld + i) % 4]) >= 0) != (i < made):
				return false
		return tn == (ld + made) % 4
	if made < 4:
		return false
	if ph == "play":
		return tr.size() < 4 and tn == (ld + tr.size()) % 4
	return tr.size() == 4 and tn == (ld + 3) % 4


## Reads a saved true/false. Anything else, such as text, counts as false.
static func flag(v: Variant) -> bool:
	return v is bool and v


static func card_list(v: Variant) -> Variant:
	if not (v is Array):
		return null
	var out: Array = []
	for x in v:
		var n: Variant = int_in(x, 0, 51)
		if n == null:
			return null
		out.append(n)
	return out
