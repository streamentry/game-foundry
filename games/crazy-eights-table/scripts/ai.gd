extends RefCounted
## The computer and the hints. Simple, fair and beatable: it reads only its own hand and
## the pile. It plays a legal card, keeps its 8s for later (unless one is its last card
## or the only way to play), dumps high cards first, prefers cards that leave it holding
## many of the suit it plays, and names the suit it holds most after an 8.

const R = preload("res://scripts/rules.gd")


static func suit_counts(hand: Array) -> Array:
	var counts := [0, 0, 0, 0]
	for c in hand:
		counts[R.suit(c)] += 1
	return counts


## The suit held most in `hand` (ties go to the one with more points, then the lower suit).
static func best_suit(hand: Array, fallback: int) -> int:
	if hand.is_empty():
		return fallback
	var counts := suit_counts(hand)
	var best := -1
	var best_key := -1
	for s in 4:
		if counts[s] == 0:
			continue
		var pts := 0
		for c in hand:
			if R.suit(c) == s:
				pts += R.points(c)
		var k: int = counts[s] * 1000 + pts
		if k > best_key:
			best_key = k
			best = s
	return best


static func _score(hand: Array, c: int) -> float:
	var rest: Array = hand.duplicate()
	rest.erase(c)
	var counts := suit_counts(rest)
	return float(R.points(c)) + 4.0 * float(counts[R.suit(c)])


## The card to play now, or -1 when nothing can be played.
static func choose_play(st: Dictionary, who: int) -> int:
	var legal: Array = R.legal_plays(st, who)
	if legal.is_empty():
		return -1
	var hand: Array = st["hands"][who]
	if hand.size() == 1:
		return legal[0]
	var plain: Array = legal.filter(func(c: int) -> bool: return not R.is_eight(c))
	if plain.is_empty():
		return legal[0]
	var best: int = plain[0]
	var best_score := -1.0
	for c in plain:
		var s := _score(hand, c)
		if s > best_score or (s == best_score and c < best):
			best_score = s
			best = c
	return best


static func choose_suit(st: Dictionary, who: int) -> int:
	return best_suit(st["hands"][who], int(st["suit"]))


## A hint for the human: {kind: "card"|"stock"|"pass", card, why}.
static func hint(st: Dictionary, who: int) -> Dictionary:
	if R.can_draw(st, who):
		return {"kind": "stock", "card": -1, "why": "You have no card that matches %s or %s. Draw from the stock." % [R.SUIT_WORD[int(st["suit"])], _rank_word(R.top(st))]}
	if R.can_pass(st, who):
		return {"kind": "pass", "card": -1, "why": "Nothing matches and the stock is empty. Pass."}
	var c := choose_play(st, who)
	if c < 0:
		return {"kind": "none", "card": -1, "why": ""}
	var hand: Array = st["hands"][who]
	var rest: Array = hand.duplicate()
	rest.erase(c)
	var why := ""
	if hand.size() == 1:
		why = "It is your last card. Play it and win the hand."
	elif R.is_eight(c):
		why ="It is the only card you can play. Name the suit you hold most."
	else:
		var same: int = suit_counts(rest)[R.suit(c)]
		var legal_eights := R.legal_plays(st, who).filter(func(x: int) -> bool: return R.is_eight(x))
		var keep := " Your 8 stays in hand for later." if not legal_eights.is_empty() else ""
		if same > 0:
			why = "The %s matches and you keep %d more %s.%s" % [R.name_of(c), same, R.SUIT_WORD[R.suit(c)], keep]
		else:
			why = "The %s matches and it is a high card to get rid of.%s" % [R.name_of(c), keep] if R.points(c) >= 8 else "The %s matches.%s" % [R.name_of(c), keep]
	return {"kind": "card", "card": c, "why": why}


static func _rank_word(c: int) -> String:
	return R.RANK_WORD[R.rank(c)] if R.RANK_WORD.has(R.rank(c)) else str(R.rank(c) + 1)
