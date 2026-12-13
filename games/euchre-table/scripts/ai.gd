extends RefCounted
## Euchre Table computer players: calling trump, the dealer's discard and card play
## from what a seated player can see (own hand, the turned card, calls, cards
## played, who showed out of a suit). Every choice comes with a one-sentence
## reason, which the player's Hint uses too. Pure.
##
## Context dictionary for play: hand, seat, trick (cards in play order),
## trick_seats (who played each), trump, maker, alone (seat going alone or -1),
## tricks[4], seen (every card played this hand), voids (4 Arrays of suits).

const R = preload("res://scripts/rules.gd")

## Expected tricks needed before a computer calls, and before it goes alone.
const CALL_AT := 2.4
const ALONE_AT := 4.2

const TRUMP_VALUE := {5: 0.7, 4: 0.5, 3: 0.35, 1: 0.3, 0: 0.25}


# ── calling ─────────────────────────────────────────────────────────────────
## Expected tricks for a hand if `trump` were trump, with the cards that earn them.
static func estimate(hand: Array, trump: int) -> Dictionary:
	var est := 0.0
	var key: Array = []
	var n := 0
	for c in hand:
		if not R.is_trump(c, trump):
			continue
		n += 1
		if R.is_right(c, trump):
			est += 1.0
			key.append(c)
		elif R.is_left(c, trump):
			est += 0.85
			key.append(c)
		else:
			est += float(TRUMP_VALUE[R.rank(c)])
			if R.rank(c) == R.ACE:
				key.append(c)
	if n >= 3:
		est += 0.15 * (n - 2)
	for s in 4:
		if s == trump:
			continue
		var cards: Array = hand.filter(func(c: int) -> bool: return R.eff_suit(c, trump) == s)
		var has_ace := R.card(s, R.ACE) in cards
		if has_ace:
			est += 0.65 if cards.size() <= 3 else 0.45
			key.append(R.card(s, R.ACE))
			if R.card(s, 4) in cards:
				est += 0.25
		if cards.is_empty() and n >= 2:
			est += 0.3
	return {"tricks": est, "key": key, "trumps": n}


## The card the dealer drops after picking up `up`: never trump unless all trump;
## prefer a lone low card (to make a void), then the lowest off-suit card.
static func choose_discard(hand: Array, trump: int) -> int:
	var off: Array = hand.filter(func(c: int) -> bool: return not R.is_trump(c, trump))
	if off.is_empty():
		var worst: int = hand[0]
		for c in hand:
			if R.power(c, trump) < R.power(worst, trump):
				worst = c
		return worst
	var best := -1
	var best_score := 1e9
	for c in off:
		var n := R.count_suit(hand, R.suit(c), trump)
		var score := float(R.rank(c)) + (0.0 if n == 1 else 3.0)
		if R.rank(c) == R.ACE:
			score += 20.0
		if score < best_score:
			best_score = score
			best = c
	return best


static func _with_pickup(hand: Array, up: int) -> Array:
	var h := hand.duplicate()
	h.append(up)
	h.erase(choose_discard(h, R.suit(up)))
	return h


## Round one: order up the turned card or pass. Returns {call: bool, alone: bool, est, reason}.
static func round1(hand: Array, seat: int, dealer: int, up: int) -> Dictionary:
	var t := R.suit(up)
	var est: float
	if seat == dealer:
		est = estimate(_with_pickup(hand, up), t)["tricks"]
	else:
		est = estimate(hand, t)["tricks"]
		var top := R.rank(up) == R.JACK or R.rank(up) == R.ACE
		if R.team(dealer) == R.team(seat):
			est += 0.35 if top else 0.2
		else:
			est -= 0.45 if top else 0.2
	return _decide(hand, seat, est, t, false)


## Round two: name the best suit other than `turned`, or pass (never when stuck).
static func round2(hand: Array, seat: int, turned: int, stuck: bool) -> Dictionary:
	var best := -1
	var best_est := -1.0
	for s in 4:
		if s == turned:
			continue
		var e: float = estimate(hand, s)["tricks"]
		if e > best_est:
			best_est = e
			best = s
	var d := _decide(hand, seat, best_est, best, stuck)
	d["suit"] = best
	return d


static func _decide(hand: Array, seat: int, est: float, t: int, must: bool) -> Dictionary:
	var info := estimate(hand, t)
	var call := est >= CALL_AT or must
	var alone: bool = call and est >= ALONE_AT and R.card(t, R.JACK) in hand
	var names: Array = []
	for c in info["key"]:
		names.append(R.call_name(c, t))
	var why: String
	if not call:
		why = "About %.0f tricks with %s as trump: not enough to call." % [maxf(est, 0.0), R.SUIT_WORDS[t]]
		if names.is_empty():
			why = "No bowers or aces for %s: pass." % R.SUIT_WORDS[t]
	else:
		why = "%s gives you about %d tricks" % [R.SUIT_WORDS[t].capitalize(), int(roundf(est))]
		if not names.is_empty():
			why += ": " + ", ".join(names)
		why += "."
		if must and est < CALL_AT:
			why = "You must name a suit; %s is your strongest." % R.SUIT_WORDS[t]
		if alone:
			why += " Strong enough to go alone."
	return {"call": call, "alone": alone, "est": est, "reason": why, "suit": t}


# ── play helpers ────────────────────────────────────────────────────────────
## True when no card of the same effective suit that outranks c is still unseen.
static func is_master(c: int, hand: Array, seen: Array, trump: int) -> bool:
	var s := R.eff_suit(c, trump)
	for o in range(R.DECK_SIZE):
		if o == c or o in hand or o in seen:
			continue
		if R.eff_suit(o, trump) == s and R.power(o, trump) > R.power(c, trump):
			return false
	return true


## Lowest card, spending off-suit before trump.
static func lowest(cards: Array, trump: int) -> int:
	var best: int = cards[0]
	for c in cards:
		var tc := R.is_trump(c, trump)
		var tb := R.is_trump(best, trump)
		if tc != tb:
			if tb:
				best = c
			continue
		if R.power(c, trump) < R.power(best, trump):
			best = c
	return best


static func highest(cards: Array, trump: int) -> int:
	var best: int = cards[0]
	for c in cards:
		var tc := R.is_trump(c, trump)
		var tb := R.is_trump(best, trump)
		if tc != tb:
			if tc:
				best = c
			continue
		if R.power(c, trump) > R.power(best, trump):
			best = c
	return best


## Lowest off-suit card from the shortest suit (to make a void), keeping aces.
static func _discard(hand: Array, legal: Array, trump: int) -> int:
	var off: Array = legal.filter(func(c: int) -> bool: return not R.is_trump(c, trump))
	if off.is_empty():
		return lowest(legal, trump)
	var best: int = off[0]
	for c in off:
		var nc := R.count_suit(hand, R.suit(c), trump)
		var nb := R.count_suit(hand, R.suit(best), trump)
		var ac := R.rank(c) == R.ACE
		var ab := R.rank(best) == R.ACE
		if ac != ab:
			if ab:
				best = c
			continue
		if nc < nb or (nc == nb and R.rank(c) < R.rank(best)):
			best = c
	return best


static func _pick(c: int, reason: String) -> Dictionary:
	return {"card": c, "reason": reason}


# ── play ────────────────────────────────────────────────────────────────────
static func choose(ctx: Dictionary) -> Dictionary:
	var hand: Array = ctx["hand"]
	var trump: int = ctx["trump"]
	var legal := R.legal(hand, ctx["trick"], trump)
	if legal.size() == 1:
		return _pick(legal[0], "It is the only card you can play.")
	if (ctx["trick"] as Array).is_empty():
		return _lead(ctx, legal)
	return _follow(ctx, legal)


static func _lead(ctx: Dictionary, legal: Array) -> Dictionary:
	var hand: Array = ctx["hand"]
	var seen: Array = ctx["seen"]
	var seat: int = ctx["seat"]
	var trump: int = ctx["trump"]
	var makers := R.team(int(ctx["maker"])) == R.team(seat)
	var trumps: Array = legal.filter(func(c: int) -> bool: return R.is_trump(c, trump))
	var top_trumps: Array = trumps.filter(func(c: int) -> bool: return is_master(c, hand, seen, trump))
	if makers and not top_trumps.is_empty() and trumps.size() >= 2:
		var c := highest(top_trumps, trump)
		return _pick(c, "%s is the top trump left: lead it to pull theirs." % R.call_name(c, trump))
	var off_masters: Array = legal.filter(func(c: int) -> bool:
		return not R.is_trump(c, trump) and is_master(c, hand, seen, trump))
	if not off_masters.is_empty():
		var c := highest(off_masters, trump)
		return _pick(c, "No one can beat %s in its suit, so cash it." % R.name_card(c))
	if makers and int(ctx["maker"]) == R.partner(seat) and not trumps.is_empty():
		var c := highest(trumps, trump)
		return _pick(c, "Partner called trump: lead trump to help.")
	if makers and not top_trumps.is_empty():
		var c := highest(top_trumps, trump)
		return _pick(c, "%s is the top trump left." % R.call_name(c, trump))
	var c := _discard(hand, legal, trump)
	return _pick(c, "Lead low from a short suit and keep your trumps.")


static func _follow(ctx: Dictionary, legal: Array) -> Dictionary:
	var hand: Array = ctx["hand"]
	var trick: Array = ctx["trick"]
	var seats: Array = ctx["trick_seats"]
	var seen: Array = ctx["seen"]
	var seat: int = ctx["seat"]
	var trump: int = ctx["trump"]
	var led := R.eff_suit(trick[0], trump)
	var wi := R.winning_index(trick, trump)
	var win_card: int = trick[wi]
	var win_seat: int = seats[wi]
	var partner_wins := R.team(win_seat) == R.team(seat)
	var last := trick.size() == R.players_in(int(ctx["alone"])) - 1
	var winners: Array = legal.filter(func(c: int) -> bool: return R.beats(c, win_card, led, trump))
	var is_void := R.count_suit(hand, led, trump) == 0
	if partner_wins:
		var safe: bool = last or is_master(win_card, hand, seen, trump)
		if safe or winners.is_empty():
			return _pick(_discard(hand, legal, trump) if is_void else lowest(legal, trump), "Your partner is winning this trick.")
	if winners.is_empty():
		return _pick(_discard(hand, legal, trump) if is_void else lowest(legal, trump), "You can't win this one, so keep your good cards.")
	var sure: Array = winners.filter(func(c: int) -> bool: return is_master(c, hand, seen, trump))
	if last:
		return _pick(lowest(winners, trump), "Win it as cheaply as you can.")
	if not sure.is_empty():
		var c := lowest(sure, trump)
		return _pick(c, "%s can't be beaten here." % R.call_name(c, trump))
	if is_void:
		return _pick(lowest(winners, trump), "Trump in low to take the trick.")
	return _pick(lowest(winners, trump), "Win it as cheaply as you can.")
