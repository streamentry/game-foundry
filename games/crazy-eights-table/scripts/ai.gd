extends RefCounted
## The computer and the hints. Simple, fair and beatable: it reads only its own hand and
## the pile. It plays a legal card, keeps its 8s for later (unless one is its last card
## or the only way to play), dumps high cards first, prefers cards that leave it holding
## many of the suit it plays, and names the suit it holds most after an 8. With action
## cards on, it likes playing a 2, queen or ace a little more (they slow the next player).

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


const ACTION_BONUS := 6.0


static func _score(hand: Array, c: int, actions: bool = false) -> float:
	var rest: Array = hand.duplicate()
	rest.erase(c)
	var counts := suit_counts(rest)
	var bonus := ACTION_BONUS if actions and R.rank(c) in [R.ACE, R.TWO, R.QUEEN] else 0.0
	return float(R.points(c)) + 4.0 * float(counts[R.suit(c)]) + bonus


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
		var s := _score(hand, c, st.get("actions", false) == true)
		if s > best_score or (s == best_score and c < best):
			best_score = s
			best = c
	return best


static func choose_suit(st: Dictionary, who: int) -> int:
	return best_suit(st["hands"][who], int(st["suit"]))


## A hint for the human: {kind: "card"|"stock"|"pass", card, why}.
static func hint(st: Dictionary, who: int) -> Dictionary:
	if R.must_draw(st, who):
		return {"kind": "stock", "card": -1, "why": "Nothing matches %s or %s. Draw from the stock." % [R.SUIT_WORD[int(st["suit"])], _rank_word(R.top(st))]}
	if R.can_pass(st, who) and R.legal_plays(st, who).is_empty():
		return {"kind": "pass", "card": -1, "why": "Nothing matches and you cannot draw. Pass."}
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
		why = "Only the 8 fits. Name the suit you hold most%s." % (", or draw to keep it" if R.can_draw(st, who) else "")
	else:
		var same: int = suit_counts(rest)[R.suit(c)]
		var legal_eights := R.legal_plays(st, who).filter(func(x: int) -> bool: return R.is_eight(x))
		var keep := " Keep your 8 for later." if not legal_eights.is_empty() else ""
		var act := R.action_of(st, c)
		if act != "":
			keep = " " + _action_phrase(act)
		if same > 0:
			why = "The %s matches. You keep %d more %s.%s" % [R.name_of(c), same, R.SUIT_WORD[R.suit(c)], keep]
		elif R.points(c) >= 8:
			why = "The %s matches. Dump this high card first.%s" % [R.name_of(c), keep]
		else:
			why = "The %s matches.%s" % [R.name_of(c), keep]
	return {"kind": "card", "card": c, "why": why}


static func _action_phrase(act: String) -> String:
	match act:
		"draw2":
			return "The next player draws two."
		"skip":
			return "It skips the next player."
		"reverse":
			return "It turns play around."
	return ""


static func _rank_word(c: int) -> String:
	return R.RANK_WORD[R.rank(c)] if R.RANK_WORD.has(R.rank(c)) else str(R.rank(c) + 1)
