extends RefCounted
## The three computer seats, and the Suggest button. It sees only what that seat may see:
## its own hand, the bids, the melds on the table and the cards played. test_partner_bot
## checks this by shuffling every unseen card and asking again.

const R = preload("res://scripts/rules.gd")
const A = preload("res://scripts/partners/auction.gd")

## Trick points a side takes when this hand names trump, fitted to simulated hands
## (see tests/sim_partner_fit.gd): base + weight x feature.
const FIT := {"base": 82.0, "length": 5.2, "trump_ace": 9.1, "trump_ten": 9.1, "ace": 13.9, "short": 10.4}
## What a partner lays down on average in a suit he did not choose.
const PARTNER_MELD := 30
## Kept back from the estimate, because half of all hands do worse than average.
const CAUTION := 5
## Overcalling your own partner needs a clearly better hand.
const OVER_PARTNER := 60


static func features(hand: Array, trump: int) -> Dictionary:
	var f := {"length": 0, "trump_ace": 0, "trump_ten": 0, "ace": 0, "short": 0}
	var n := [0, 0, 0, 0]
	for c in hand:
		n[R.suit(c)] += 1
		if R.suit(c) == trump:
			f["length"] += 1
			f["trump_ace"] += int(R.rank(c) == 5)
			f["trump_ten"] += int(R.rank(c) == 4)
		else:
			f["ace"] += int(R.rank(c) == 5)
	for s in 4:
		if s != trump:
			f["short"] += maxi(0, 2 - n[s])
	return f


static func trick_estimate(hand: Array, trump: int) -> int:
	var f := features(hand, trump)
	var v: float = FIT["base"]
	for k in f:
		v += FIT[k] * f[k]
	return clampi(int(round(v / 10.0)) * 10, 0, A.HAND_POINTS)


## The best trump for this hand: {suit, meld, tricks, total}. The total counts an average partner.
static func value(hand: Array) -> Dictionary:
	var best := {}
	for s in 4:
		var m: int = A.meld(hand, s)["points"]
		var t := trick_estimate(hand, s)
		var total := m + t + PARTNER_MELD
		if best.is_empty() or total > best["total"]:
			best = {"suit": s, "meld": m, "tricks": t, "total": total}
	return best


## The amount to call, or 0 to pass.
static func choose_bid(hand: Array, seat: int, st: Dictionary) -> int:
	var least := A.least_bid(st)
	var top: int = value(hand)["total"] - CAUTION
	if int(st["bidder"]) >= 0 and A.side(st["bidder"]) == A.side(seat):
		top -= OVER_PARTNER
	if least > mini(top, A.MAX_BID):
		return 0
	# A strong hand jumps, so an auction takes few turns.
	var room := top - least
	return mini(least + (30 if room >= 90 else (20 if room >= 50 else 0)), A.MAX_BID)


static func choose_trump(hand: Array) -> int:
	return value(hand)["suit"]


## {card, why}.
static func choose_card(hand: Array, seat: int, st: Dictionary) -> Dictionary:
	var trick: Array = st["trick"]
	var trump: int = st["trump"]
	var options: Array = A.legal(hand, trick, trump)
	if options.size() == 1:
		return {"card": options[0], "why": "only"}
	var unseen := {}
	for c in 48:
		unseen[c] = true
	for c in hand + st["played"] + trick:
		unseen.erase(c)
	if trick.is_empty():
		return _lead(hand, seat, st, unseen)
	var at := A.winning(trick, trump)
	var top: int = trick[at]
	var ours: bool = A.side(st["trick_seats"][at]) == A.side(seat)
	var last := trick.size() == 3
	var beating := options.filter(func(c: int) -> bool: return R.beats(c, top, trump))
	if ours and (last or _boss(top, unseen)):
		var give := options.filter(func(c: int) -> bool: return not c in beating)
		if give.is_empty():
			give = options
		return {"card": _pick(give, func(c: int) -> int: return _gift(c, trump)), "why": "feed"}
	if beating.is_empty():
		return {"card": _pick(options, func(c: int) -> int: return -_worth(c, trump)), "why": "back" if ours else "low"}
	if last:
		return {"card": _pick(beating, func(c: int) -> int: return _gift(c, trump)), "why": "take"}
	var sure := beating.filter(func(c: int) -> bool: return _boss(c, unseen))
	if not sure.is_empty():
		return {"card": _pick(sure, func(c: int) -> int: return -_worth(c, trump)), "why": "boss"}
	return {"card": _pick(beating, func(c: int) -> int: return -_worth(c, trump)), "why": "force"}


static func _lead(hand: Array, seat: int, st: Dictionary, unseen: Dictionary) -> Dictionary:
	var trump: int = st["trump"]
	var out_trumps := 0
	for c in unseen:
		out_trumps += int(R.suit(c) == trump)
	var trumps := hand.filter(func(c: int) -> bool: return R.suit(c) == trump)
	var plain := hand.filter(func(c: int) -> bool: return R.suit(c) != trump)
	var calling: bool = A.side(st["bidder"]) == A.side(seat)
	var boss_plain := plain.filter(func(c: int) -> bool: return _boss(c, unseen))
	var boss_trump := trumps.filter(func(c: int) -> bool: return _boss(c, unseen))
	if calling and trumps.size() >= 4 and out_trumps > 0 and not boss_trump.is_empty():
		return {"card": _pick(boss_trump, func(c: int) -> int: return -_worth(c, trump)), "why": "draw"}
	if not boss_plain.is_empty():
		return {"card": _pick(boss_plain, func(c: int) -> int: return _worth(c, trump)), "why": "cash"}
	if out_trumps == 0 and not boss_trump.is_empty():
		return {"card": boss_trump[0], "why": "cash"}
	if plain.is_empty():
		return {"card": _pick(trumps, func(c: int) -> int: return -_worth(c, trump)), "why": "small"}
	var count := func(s: int) -> int:
		return plain.filter(func(c: int) -> bool: return R.suit(c) == s).size()
	return {"card": _pick(plain, func(c: int) -> int: return -_worth(c, trump) * 10 - count.call(R.suit(c))), "why": "small"}


## No unseen card can beat this one in its own suit.
static func _boss(c: int, unseen: Dictionary) -> bool:
	for u in unseen:
		if R.suit(u) == R.suit(c) and R.rank(u) > R.rank(c):
			return false
	return true


## What a card is worth keeping: points, and more for trumps and aces.
static func _worth(c: int, trump: int) -> int:
	return R.VALUES[R.rank(c)] + (15 if R.suit(c) == trump else 0) + (6 if R.rank(c) == 5 else 0)


## What is good to throw on a trick your side wins: tens and kings, not aces or trumps.
static func _gift(c: int, trump: int) -> int:
	var v: int = [0, 2, 3, 6, 10, 4][R.rank(c)]
	return v - (12 if R.suit(c) == trump else 0)


static func _pick(cards: Array, score: Callable) -> int:
	var best: int = cards[0]
	var top: int = score.call(best)
	for c in cards:
		var v: int = score.call(c)
		if v > top or (v == top and R.rank(c) == R.rank(best) and c < best):
			best = c
			top = v
	return best
