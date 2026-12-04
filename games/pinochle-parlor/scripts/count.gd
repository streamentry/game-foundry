extends RefCounted
## "Still out" counter: cards the player has not seen, from public information only.
const R = preload("res://scripts/rules.gd")

## All 48 ids that are not in stock, not in either hand, and not the lead card. Sorted ascending.
static func played(stock: Array, hands: Array, lead: int) -> Array:
	var stock_set := {}
	for c in stock:
		stock_set[c] = true
	var hand_set := {}
	for hand in hands:
		for c in hand:
			hand_set[c] = true
	var out: Array = []
	for c in range(48):
		if stock_set.has(c) or hand_set.has(c) or c == lead:
			continue
		out.append(c)
	return out

## Counts of aces, tens and trumps not yet seen. Seen = in hand, played, or extra_seen.
static func unseen(hand: Array, played_cards: Array, trump: int, extra_seen: Array = []) -> Dictionary:
	var seen := {}
	for c in hand:
		seen[c] = true
	for c in played_cards:
		seen[c] = true
	for c in extra_seen:
		seen[c] = true
	var aces := 0
	var tens := 0
	var trumps := 0
	for c in range(48):
		if seen.has(c):
			continue
		if R.rank(c) == 5:
			aces += 1
		if R.rank(c) == 4:
			tens += 1
		if R.suit(c) == trump:
			trumps += 1
	return {"aces": aces, "tens": tens, "trumps": trumps}

static func line(u: Dictionary) -> String:
	return "Still out: aces %d · tens %d · trumps %d" % [u["aces"], u["tens"], u["trumps"]]
