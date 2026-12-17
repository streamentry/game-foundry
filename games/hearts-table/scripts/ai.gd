extends RefCounted
## Hearts Table computer players: passing and card play from what a seated player
## can see (own hand, cards played, who showed out of a suit). Every choice comes
## with a one-sentence reason, which the player's Hint uses too. Pure.
##
## Context dictionary for play: hand, seat, trick (cards in play order), leader,
## first (first trick of the hand), broken, seen (every card played this hand,
## current trick too), voids (Array of 4 Arrays of suits each seat has shown out of).

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")


# ── passing ─────────────────────────────────────────────────────────────────
## How badly a card wants to leave the hand: high spades around the queen, high
## hearts, and high cards in short suits come first.
static func danger(c: int, hand: Array) -> float:
	var s := R.suit(c)
	var r := R.rank(c)
	var n := R.count_suit(hand, s)
	if s == R.SPADE:
		if n >= 5:
			return float(r)  # a long spade suit protects the queen
		if c == R.QUEEN_SPADES:
			return 100.0
		if r >= 11:
			return 90.0 + r
		return float(r)
	if s == R.HEART:
		return 40.0 + r * 2.0
	var short := 12.0 if n <= 2 else 0.0
	return r * 2.5 + short


static func choose_pass(hand: Array) -> Dictionary:
	var ranked := hand.duplicate()
	ranked.sort_custom(func(a: int, b: int) -> bool: return danger(a, hand) > danger(b, hand))
	var cards: Array = ranked.slice(0, R.PASS_COUNT)
	var names: Array = cards.map(func(c: int) -> String: return R.name_card(c))
	var why := I18n.t("they are the most likely to win tricks with points")
	if R.QUEEN_SPADES in cards:
		why = I18n.t("the queen of spades is 13 points; the others are high")
	return {"cards": cards, "reason": I18n.t("Pass %s, %s and %s: %s.") % [names[0], names[1], names[2], why]}


# ── play ────────────────────────────────────────────────────────────────────
static func lowest(cards: Array) -> int:
	var best: int = cards[0]
	for c in cards:
		if R.rank(c) < R.rank(best):
			best = c
	return best


static func highest(cards: Array) -> int:
	var best: int = cards[0]
	for c in cards:
		if R.rank(c) > R.rank(best):
			best = c
	return best


static func _pick(card: int, reason: String) -> Dictionary:
	return {"card": card, "reason": reason}


static func choose(ctx: Dictionary) -> Dictionary:
	var hand: Array = ctx["hand"]
	var trick: Array = ctx["trick"]
	var legal: Array = R.legal(hand, trick, ctx["broken"], ctx["first"])
	if legal.size() == 1:
		return _pick(legal[0], I18n.t("%s is the only card you can play.") % R.name_card(legal[0]))
	if trick.is_empty():
		return _lead(ctx, legal)
	if R.suit(legal[0]) == R.suit(trick[0]) and R.count_suit(hand, R.suit(trick[0])) > 0:
		return _follow(ctx, legal)
	return _discard(ctx, legal)


static func _queen_out(ctx: Dictionary) -> bool:
	return not R.QUEEN_SPADES in ctx["seen"] and not R.QUEEN_SPADES in ctx["hand"]


static func _lead(ctx: Dictionary, legal: Array) -> Dictionary:
	var hand: Array = ctx["hand"]
	# Flush out the queen with a spade that cannot catch her.
	if _queen_out(ctx) and not (R.SPADE * 13 + 11) in hand and not (R.SPADE * 13 + 12) in hand:
		var low_spades: Array = legal.filter(func(c: int) -> bool: return R.suit(c) == R.SPADE)
		if not low_spades.is_empty():
			var c := highest(low_spades)
			return _pick(c, I18n.t("Lead %s: it can't catch the queen of spades, and it may force her out.") % R.name_card(c))
	# Otherwise lead low from a suit that is not spades when the high spades are yours.
	var guard: bool = R.QUEEN_SPADES in hand or (R.SPADE * 13 + 11) in hand or (R.SPADE * 13 + 12) in hand
	var pool: Array = legal.filter(func(c: int) -> bool:
		return not (guard and R.suit(c) == R.SPADE) and R.suit(c) != R.HEART)
	if pool.is_empty():
		pool = legal
	var c := lowest(pool)
	return _pick(c, I18n.t("Lead low: %s is unlikely to win the trick.") % R.name_card(c))


static func _follow(ctx: Dictionary, legal: Array) -> Dictionary:
	var trick: Array = ctx["trick"]
	var led := R.suit(trick[0])
	var win: int = trick[R.winning_index(trick)]
	var last: bool = trick.size() == 3
	var pts := R.trick_points(trick)
	# Drop the queen under a higher spade.
	if R.QUEEN_SPADES in legal and led == R.SPADE and R.rank(win) > R.rank(R.QUEEN_SPADES):
		return _pick(R.QUEEN_SPADES, I18n.t("Drop the queen of spades under %s: it gives the 13 points away.") % R.name_card(win))
	var under: Array = legal.filter(func(c: int) -> bool: return not R.beats(c, win, led) and c != R.QUEEN_SPADES)
	if last and pts == 0:
		var safe: Array = legal.filter(func(c: int) -> bool: return c != R.QUEEN_SPADES)
		if not safe.is_empty():
			var c := highest(safe)
			return _pick(c, I18n.t("No points in this trick, so %s can win it safely.") % R.name_card(c))
	if not under.is_empty():
		var c := highest(under)
		return _pick(c, I18n.t("%s stays under %s, so you don't take the trick.") % [R.name_card(c), R.name_card(win)])
	var take: Array = legal.filter(func(c: int) -> bool: return c != R.QUEEN_SPADES)
	if take.is_empty():
		take = legal
	if last:
		var c := highest(take)
		return _pick(c, I18n.t("You must win this trick, so win it with your highest, %s.") % R.name_card(c))
	var c := lowest(take)
	return _pick(c, I18n.t("Every card wins for now; %s is the cheapest, and a later card may go higher.") % R.name_card(c))


static func _discard(ctx: Dictionary, legal: Array) -> Dictionary:
	var hand: Array = ctx["hand"]
	if R.QUEEN_SPADES in legal:
		return _pick(R.QUEEN_SPADES, I18n.t("You can't follow suit: give away the queen of spades."))
	if _queen_out(ctx):
		for r in [12, 11]:
			var c: int = R.SPADE * 13 + r
			if c in legal:
				return _pick(c, I18n.t("You can't follow suit: shed %s before the queen of spades can land on it.") % R.name_card(c))
	var hearts: Array = legal.filter(func(c: int) -> bool: return R.suit(c) == R.HEART)
	if not hearts.is_empty():
		var c := highest(hearts)
		return _pick(c, I18n.t("You can't follow suit: give away %s, a point card.") % R.name_card(c))
	# Shed the highest card of the shortest suit to make a void.
	var best: int = legal[0]
	var best_score := -1.0
	for c in legal:
		var score := R.rank(c) * 2.0 + (13 - R.count_suit(hand, R.suit(c)))
		if score > best_score:
			best_score = score
			best = c
	return _pick(best, I18n.t("You can't follow suit: shed %s, a high card that could win a trick later.") % R.name_card(best))
