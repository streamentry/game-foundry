extends RefCounted
## Euchre Table rules: four-player partnership Euchre. Pure functions, no nodes.
## House rules (README): 24 cards (9 to ace), five each, one card turned up.
## Round one: each player in turn may order the dealer to pick it up (its suit
## becomes trump) or pass. Round two: name any other suit or pass; if all pass,
## the dealer must name one ("stick the dealer"). The caller may go alone, and
## the partner sits out. Trump ranks: jack of trump (right bower), jack of the
## same colour (left bower, counts as trump), then A K Q 10 9. Makers take 3 or 4
## tricks: 1 point; all 5: 2 points (4 alone). Fewer than 3: defenders score 2
## (euchred). First to the target (10, or 5 in a short game) wins.
## Seats run clockwise: 0 You (south), 1 West, 2 Partner (north), 3 East.
## Teams: seats 0 and 2 ("Us"), seats 1 and 3 ("Them").
## Cards are ints 0..23: suit = c / 6 (clubs, diamonds, hearts, spades),
## rank = c % 6 (0 is the nine, 2 the jack, 5 the ace).

const SUITS := ["C", "D", "H", "S"]
const RANKS := ["9", "10", "J", "Q", "K", "A"]
const GLYPHS := ["♣", "♦", "♥", "♠"]
const SUIT_WORDS := ["clubs", "diamonds", "hearts", "spades"]
const RANK_WORDS := ["nine", "ten", "jack", "queen", "king", "ace"]
const JACK := 2
const ACE := 5
const DECK_SIZE := 24
const HAND_SIZE := 5
# Hand display order before trump: alternate colours (spades, hearts, clubs, diamonds).
const DISPLAY_ORDER := [3, 2, 0, 1]


static func suit(c: int) -> int:
	return c / 6


static func rank(c: int) -> int:
	return c % 6


static func card(s: int, r: int) -> int:
	return s * 6 + r


static func team(seat: int) -> int:
	return seat % 2


static func partner(seat: int) -> int:
	return (seat + 2) % 4


static func next_seat(seat: int) -> int:
	return (seat + 1) % 4


## The other suit of the same colour: clubs with spades, diamonds with hearts.
static func same_colour(s: int) -> int:
	return 3 - s


static func deck() -> Array:
	var d: Array = []
	for c in range(DECK_SIZE):
		d.append(c)
	return d


static func name_card(c: int) -> String:
	return RANKS[rank(c)] + GLYPHS[suit(c)]


static func words(c: int) -> String:
	return "%s of %s" % [RANK_WORDS[rank(c)], SUIT_WORDS[suit(c)]]


static func is_right(c: int, trump: int) -> bool:
	return trump >= 0 and c == card(trump, JACK)


static func is_left(c: int, trump: int) -> bool:
	return trump >= 0 and c == card(same_colour(trump), JACK)


## The suit a card follows: the left bower belongs to trump.
static func eff_suit(c: int, trump: int) -> int:
	return trump if is_left(c, trump) else suit(c)


static func is_trump(c: int, trump: int) -> bool:
	return trump >= 0 and eff_suit(c, trump) == trump


## Strength within its own (effective) suit: higher wins.
static func power(c: int, trump: int) -> int:
	if is_right(c, trump):
		return 20
	if is_left(c, trump):
		return 19
	return rank(c) + (10 if is_trump(c, trump) else 0)


## Short name that says a bower is a bower.
static func call_name(c: int, trump: int) -> String:
	if is_right(c, trump):
		return "%s (right bower)" % name_card(c)
	if is_left(c, trump):
		return "%s (left bower)" % name_card(c)
	return name_card(c)


## Your hand in display order: trump first (bowers on top), then suits alternating colour.
static func sorted_hand(hand: Array, trump: int = -1) -> Array:
	var out := hand.duplicate()
	var order: Array = DISPLAY_ORDER.duplicate()
	if trump >= 0:
		order.erase(trump)
		order.push_front(trump)
	out.sort_custom(func(a: int, b: int) -> bool:
		var sa: int = order.find(eff_suit(a, trump))
		var sb: int = order.find(eff_suit(b, trump))
		if sa != sb:
			return sa < sb
		return power(a, trump) > power(b, trump))
	return out


static func count_suit(hand: Array, s: int, trump: int) -> int:
	var n := 0
	for c in hand:
		if eff_suit(c, trump) == s:
			n += 1
	return n


## Cards that may be played. `trick` holds the cards already played to this trick, in order.
static func legal(hand: Array, trick: Array, trump: int) -> Array:
	if hand.is_empty():
		return []
	if trick.is_empty():
		return hand.duplicate()
	var led := eff_suit(trick[0], trump)
	var follow: Array = hand.filter(func(c: int) -> bool: return eff_suit(c, trump) == led)
	return follow if not follow.is_empty() else hand.duplicate()


## Why a card cannot be played now, or "" if it can.
static func illegal_reason(hand: Array, trick: Array, trump: int, c: int) -> String:
	if c in legal(hand, trick, trump):
		return ""
	var led := eff_suit(trick[0], trump)
	if led == trump:
		return "Follow trump (%s) while you hold one." % SUIT_WORDS[trump]
	if is_left(c, trump):
		return "That jack counts as trump now. Follow %s." % SUIT_WORDS[led]
	return "Follow %s while you hold one." % SUIT_WORDS[led]


## True when card a beats card b in a trick whose led suit is `led`.
static func beats(a: int, b: int, led: int, trump: int) -> bool:
	var ta := is_trump(a, trump)
	var tb := is_trump(b, trump)
	if ta != tb:
		return ta
	var sa := eff_suit(a, trump)
	var sb := eff_suit(b, trump)
	if sa == sb:
		return power(a, trump) > power(b, trump)
	return sa == led


## Index of the card currently winning the trick.
static func winning_index(trick: Array, trump: int) -> int:
	if trick.is_empty():
		return -1
	var led := eff_suit(trick[0], trump)
	var best := 0
	for i in range(1, trick.size()):
		if beats(trick[i], trick[best], led, trump):
			best = i
	return best


## Seats in play order this hand: everyone, or skipping the partner of a lone caller.
static func active(seat: int, alone_seat: int) -> bool:
	return alone_seat < 0 or seat != partner(alone_seat)


static func next_active(seat: int, alone_seat: int) -> int:
	var s := next_seat(seat)
	while not active(s, alone_seat):
		s = next_seat(s)
	return s


static func players_in(alone_seat: int) -> int:
	return 3 if alone_seat >= 0 else 4


## The seat that leads the first trick: left of the dealer (skipping a sitting-out partner).
static func first_leader(dealer: int, alone_seat: int) -> int:
	var s := next_seat(dealer)
	return s if active(s, alone_seat) else next_seat(s)


## Scores one hand. `tricks` per seat, `maker` the calling seat, `alone` true when it went alone.
## Returns {delta: [us, them], euchred: bool, march: bool, lines: [[{text, pts}], [...]], maker_team}.
static func score_hand(tricks: Array, maker: int, alone: bool) -> Dictionary:
	var mt := team(maker)
	var took := int(tricks[mt]) + int(tricks[mt + 2])
	var delta := [0, 0]
	var lines := [[], []]
	var euchred := took < 3
	var march := took == 5
	if euchred:
		delta[1 - mt] = 2
		lines[1 - mt].append({"text": "Euchred them", "pts": 2})
		lines[mt].append({"text": "Called, took %d" % took, "pts": 0})
	elif march:
		var pts := 4 if alone else 2
		delta[mt] = pts
		lines[mt].append({"text": "All 5 tricks%s" % (" alone" if alone else ""), "pts": pts})
		lines[1 - mt].append({"text": "Took 0", "pts": 0})
	else:
		delta[mt] = 1
		lines[mt].append({"text": "Called, took %d" % took, "pts": 1})
		lines[1 - mt].append({"text": "Took %d" % (5 - took), "pts": 0})
	return {"delta": delta, "euchred": euchred, "march": march, "lines": lines, "maker_team": mt}


static func seat_word(s: int) -> String:
	return ["you", "West", "Partner", "East"][s]


## Winning team index, or -1 while the game goes on.
static func winner(scores: Array, target: int) -> int:
	if maxi(int(scores[0]), int(scores[1])) < target or int(scores[0]) == int(scores[1]):
		return -1
	return 0 if int(scores[0]) > int(scores[1]) else 1
