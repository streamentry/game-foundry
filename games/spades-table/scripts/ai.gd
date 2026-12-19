extends RefCounted
## Spades Table computer players: bidding and card play from what a seated player
## can see (own hand, bids, cards played, who showed out of a suit). Every choice
## comes with a one-sentence reason, which the player's Hint uses too. Pure.
##
## Context dictionary for play: hand, seat, trick (cards in play order), leader,
## bids[4], tricks[4], broken, seen (every card played this hand, current trick too),
## voids (Array of 4 Arrays of suits each seat has shown out of).

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")


# ── bidding ─────────────────────────────────────────────────────────────────
static func _ranks_in(hand: Array, s: int) -> Array:
	var out: Array = []
	for c in hand:
		if R.suit(c) == s:
			out.append(R.rank(c))
	out.sort()
	out.reverse()
	return out


## Expected tricks for a hand, with the cards that earn them.
static func estimate(hand: Array) -> Dictionary:
	var est := 0.0
	var sure: Array = []
	for s in 3:
		var rs := _ranks_in(hand, s)
		var n := rs.size()
		if 12 in rs:
			est += 1.0 if n <= 6 else 0.8
			sure.append(s * 13 + 12)
		if 11 in rs:
			if n == 1:
				est += 0.2
			elif n <= 5:
				est += 0.9 if 12 in rs else 0.6
				sure.append(s * 13 + 11)
			else:
				est += 0.4
		if 10 in rs and n >= 3 and n <= 5 and (12 in rs or 11 in rs):
			est += 0.4
	var sp := _ranks_in(hand, R.SPADE)
	var ns := sp.size()
	var honours := 0
	for pair in [[12, 1.0, 1], [11, 0.9, 2], [10, 0.7, 3], [9, 0.4, 4]]:
		if pair[0] in sp and ns >= pair[2]:
			est += pair[1]
			honours += 1
			if pair[1] >= 0.7:
				sure.append(R.SPADE * 13 + int(pair[0]))
	var long := maxi(0, ns - maxi(3, honours))
	est += long * 0.85
	var spare := maxi(0, ns - honours - long)
	for s in 3:
		var n := R.count_suit(hand, s)
		if spare <= 0:
			break
		if n == 0:
			est += minf(spare, 2) * 0.55
			spare -= 2
		elif n == 1:
			est += 0.45
			spare -= 1
	return {"tricks": est, "sure": sure, "long_spades": long}


## True when a hand is a fair Nil: no ace, no high spade, few spades, no long high suit.
static func nil_ok(hand: Array) -> bool:
	var sp := _ranks_in(hand, R.SPADE)
	if sp.size() > 3 or (not sp.is_empty() and sp[0] >= 9):
		return false
	for s in 3:
		var rs := _ranks_in(hand, s)
		if 12 in rs or (11 in rs and rs.size() <= 3):
			return false
		# A suit with no low card (below 7) is hard to duck.
		if not rs.is_empty() and rs[rs.size() - 1] >= 5:
			return false
	return estimate(hand)["tricks"] < 1.0


## The computer's bid. `partner_bid` is -1 when the partner has not bid yet.
static func choose_bid(hand: Array, partner_bid: int) -> int:
	if partner_bid != R.NIL and nil_ok(hand):
		return R.NIL
	var e: float = estimate(hand)["tricks"]
	return clampi(int(roundf(e)), 1, 13)


## Suggested bid and the reason, for the player's Hint.
static func bid_hint(hand: Array, partner_bid: int) -> Dictionary:
	var b := choose_bid(hand, partner_bid)
	if b == R.NIL:
		return {"bid": b, "reason": I18n.t("No aces or high spades and a low card in every suit: Nil could earn 100.")}
	var info := estimate(hand)
	var names: Array = []
	for c in info["sure"]:
		names.append(R.name_card(c))
	var long_n: int = info["long_spades"]
	var long_text := ""
	if long_n > 0:
		long_text = I18n.t("%d long spade") % long_n if long_n == 1 else I18n.t("%d long spades") % long_n
	var why := ""
	if not names.is_empty() and long_n > 0:
		why = I18n.t("About %d tricks: %s and %s.") % [b, ", ".join(names), long_text]
	elif not names.is_empty():
		why = I18n.t("About %d tricks: %s.") % [b, ", ".join(names)]
	elif long_n > 0:
		why = I18n.t("About %d tricks: %s.") % [b, long_text]
	else:
		why = I18n.t("About %d tricks.") % b
	return {"bid": b, "reason": why}


# ── play helpers ────────────────────────────────────────────────────────────
## Cards of the same suit, higher than c, that no one has played and are not in `hand`.
static func higher_out(c: int, hand: Array, seen: Array) -> int:
	var n := 0
	for r in range(R.rank(c) + 1, 13):
		var other := R.suit(c) * 13 + r
		if not other in hand and not other in seen:
			n += 1
	return n


static func is_master(c: int, hand: Array, seen: Array) -> bool:
	return higher_out(c, hand, seen) == 0


static func lowest(cards: Array) -> int:
	var best: int = cards[0]
	for c in cards:
		if R.rank(c) < R.rank(best) or (R.rank(c) == R.rank(best) and R.suit(best) == R.SPADE):
			best = c
	return best


static func highest(cards: Array) -> int:
	var best: int = cards[0]
	for c in cards:
		if R.rank(c) > R.rank(best):
			best = c
	return best


static func _plain(cards: Array) -> Array:
	return cards.filter(func(c: int) -> bool: return R.suit(c) != R.SPADE)


## Tricks the seat's team still needs for its contract (0 or less when made).
static func team_need(ctx: Dictionary) -> int:
	var t := R.team(int(ctx["seat"]))
	return R.contract(ctx["bids"], t) - R.counted_tricks(ctx["bids"], ctx["tricks"], t)


static func _is_nil(ctx: Dictionary, seat: int) -> bool:
	return int(ctx["bids"][seat]) == R.NIL


## Lowest card from the shortest plain suit (to make a is_void), else lowest spade.
static func _discard(hand: Array, legal: Array) -> int:
	var plain := _plain(legal)
	if plain.is_empty():
		return lowest(legal)
	var best := -1
	for c in plain:
		if best < 0:
			best = c
			continue
		var nc := R.count_suit(hand, R.suit(c))
		var nb := R.count_suit(hand, R.suit(best))
		if nc < nb or (nc == nb and R.rank(c) < R.rank(best)):
			best = c
	return best


static func _pick(card: int, reason: String) -> Dictionary:
	return {"card": card, "reason": reason}


# ── play ────────────────────────────────────────────────────────────────────
static func choose(ctx: Dictionary) -> Dictionary:
	var hand: Array = ctx["hand"]
	var legal := R.legal(hand, ctx["trick"], ctx["broken"])
	if legal.size() == 1:
		return _pick(legal[0], I18n.t("It is the only card you can play."))
	if (ctx["trick"] as Array).is_empty():
		return _lead(ctx, legal)
	return _follow(ctx, legal)


static func _lead(ctx: Dictionary, legal: Array) -> Dictionary:
	var hand: Array = ctx["hand"]
	var seen: Array = ctx["seen"]
	var seat: int = ctx["seat"]
	if _is_nil(ctx, seat):
		var plain := _plain(legal)
		return _pick(lowest(plain if not plain.is_empty() else legal), I18n.t("Lead low to stay out of tricks for your Nil."))
	var masters: Array = legal.filter(func(c: int) -> bool: return is_master(c, hand, seen))
	var opp_voids: Array = []
	for s in [R.next_seat(seat), R.partner(R.next_seat(seat))]:
		opp_voids.append_array(ctx["voids"][s])
	var safe_masters: Array = masters.filter(func(c: int) -> bool:
		return R.suit(c) == R.SPADE or not R.suit(c) in opp_voids)
	if _is_nil(ctx, R.partner(seat)) and not safe_masters.is_empty():
		return _pick(highest(safe_masters), I18n.t("Lead a winner to shield your partner's Nil."))
	if team_need(ctx) > 0 and not safe_masters.is_empty():
		var plain_m := _plain(safe_masters)
		var c: int = highest(plain_m) if not plain_m.is_empty() else highest(safe_masters)
		return _pick(c, I18n.t("No one can beat %s, so lead it.") % R.name_card(c))
	# Lead low from the longest plain suit the opponents can still follow.
	var plain := _plain(legal)
	var pool: Array = plain.filter(func(c: int) -> bool: return not R.suit(c) in opp_voids)
	if pool.is_empty():
		pool = plain if not plain.is_empty() else legal
	var best: int = pool[0]
	for c in pool:
		var nc := R.count_suit(hand, R.suit(c))
		var nb := R.count_suit(hand, R.suit(best))
		if nc > nb or (nc == nb and R.rank(c) < R.rank(best)):
			best = c
	if R.suit(best) == R.SPADE:
		best = lowest(pool)
	return _pick(best, I18n.t("Lead low from your longest suit and keep your winners."))


static func _follow(ctx: Dictionary, legal: Array) -> Dictionary:
	var hand: Array = ctx["hand"]
	var trick: Array = ctx["trick"]
	var seen: Array = ctx["seen"]
	var seat: int = ctx["seat"]
	var leader: int = ctx["leader"]
	var led := R.suit(trick[0])
	var wi := R.winning_index(trick)
	var win_card: int = trick[wi]
	var win_seat := R.seat_of(leader, wi)
	var partner_wins := R.team(win_seat) == R.team(seat)
	var last := trick.size() == 3
	var winners: Array = legal.filter(func(c: int) -> bool: return R.beats(c, win_card, led))
	var losers: Array = legal.filter(func(c: int) -> bool: return not R.beats(c, win_card, led))
	var is_void := R.count_suit(hand, led) == 0
	# Your own Nil: stay under the winning card.
	if _is_nil(ctx, seat):
		if not losers.is_empty():
			var plain_l := _plain(losers)
			return _pick(highest(plain_l if not plain_l.is_empty() else losers), I18n.t("Stay under %s to keep your Nil.") % R.name_card(win_card))
		return _pick(highest(legal), I18n.t("Every card wins here, so spend your highest."))
	var p := R.partner(seat)
	# Partner bid Nil: take the trick from them, or play high before they do.
	if _is_nil(ctx, p) and int(ctx["tricks"][p]) == 0:
		var partner_played := trick.size() > (p - leader + 4) % 4
		if partner_played and win_seat == p and not winners.is_empty():
			return _pick(lowest(winners), I18n.t("Cover your partner's Nil by taking the trick."))
		if not partner_played and not winners.is_empty():
			return _pick(highest(winners), I18n.t("Play high so your partner can stay under it."))
	# An opponent bid Nil and is winning: let them keep it.
	if _is_nil(ctx, win_seat) and R.team(win_seat) != R.team(seat) and int(ctx["tricks"][win_seat]) == 0 and not losers.is_empty():
		return _pick(lowest(losers), I18n.t("Let the Nil bidder keep this trick."))
	var need := team_need(ctx)
	if need <= 0:
		if not losers.is_empty():
			return _pick(highest(losers), I18n.t("Your team has its bid; duck to avoid a bag."))
		return _pick(lowest(winners), I18n.t("Every card wins, so win cheaply."))
	if partner_wins:
		var safe: bool = last or is_master(win_card, hand, seen) or R.suit(win_card) == R.SPADE and not is_void
		var sure_over: Array = winners.filter(func(c: int) -> bool: return is_master(c, hand, seen) and R.suit(c) == led)
		if not safe and not sure_over.is_empty():
			return _pick(lowest(sure_over), I18n.t("Make your partner's trick safe with a card that can't be beaten."))
		if not losers.is_empty():
			return _pick(_discard(hand, losers) if is_void else lowest(losers), I18n.t("Your partner is winning this trick."))
	if winners.is_empty():
		return _pick(_discard(hand, legal) if is_void else lowest(legal), I18n.t("You can't win this one, so keep your good cards."))
	if last:
		var c := lowest(winners)
		return _pick(c, I18n.t("Win it as cheaply as you can."))
	if is_void:
		return _pick(lowest(winners), I18n.t("Trump with a low spade to win the trick."))
	var sure: Array = winners.filter(func(c: int) -> bool: return is_master(c, hand, seen))
	if not sure.is_empty():
		return _pick(lowest(sure), I18n.t("%s can't be beaten in this suit.") % R.name_card(lowest(sure)))
	if trick.size() == 2:
		return _pick(highest(winners), I18n.t("Third seat plays high to force out the big cards."))
	if not losers.is_empty():
		return _pick(lowest(losers), I18n.t("Second seat plays low and waits."))
	return _pick(lowest(winners), I18n.t("Win it as cheaply as you can."))
