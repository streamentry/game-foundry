extends RefCounted
const I18n = preload("res://scripts/i18n.gd")
## Spades Table rules: four-player partnership Spades. Pure functions, no nodes.
## House rules (README): bids 0-13, 0 is Nil (100 points), no blind nil; spades
## cannot be led until broken unless a hand holds only spades; a team makes its
## contract (sum of its non-Nil bids) for 10 per bid trick plus 1 per extra trick
## (a bag); 10 bags cost 100; a Nil bidder's tricks do not help the contract and
## count as bags. Seats run clockwise: 0 You (south), 1 West, 2 Partner (north),
## 3 East. Teams: seats 0 and 2 ("Us"), seats 1 and 3 ("Them").
## Cards are ints 0..51: suit = c / 13 (clubs, diamonds, hearts, spades),
## rank = c % 13 (0 is the two, 12 is the ace).

const SUITS := ["C", "D", "H", "S"]
const RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const GLYPHS := ["♣", "♦", "♥", "♠"]
const SUIT_WORDS := ["clubs", "diamonds", "hearts", "spades"]
const RANK_WORDS := ["two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
	"jack", "queen", "king", "ace"]
const SPADE := 3
const NIL := 0
const BAG_LIMIT := 10
const BAG_PENALTY := 100
const NIL_POINTS := 100
# Hand display order: alternate colours (spades, hearts, clubs, diamonds).
const DISPLAY_ORDER := [3, 2, 0, 1]


static func suit(c: int) -> int:
	return c / 13


static func rank(c: int) -> int:
	return c % 13


static func team(seat: int) -> int:
	return seat % 2


static func partner(seat: int) -> int:
	return (seat + 2) % 4


static func next_seat(seat: int) -> int:
	return (seat + 1) % 4


static func deck() -> Array:
	var d: Array = []
	for c in range(52):
		d.append(c)
	return d


static func name_card(c: int) -> String:
	return RANKS[rank(c)] + GLYPHS[suit(c)]


static func words(c: int) -> String:
	return I18n.t("%s of %s") % [I18n.t(RANK_WORDS[rank(c)]), I18n.t(SUIT_WORDS[suit(c)])]


## Your hand in display order: suits alternate colour, high cards first.
static func sorted_hand(hand: Array) -> Array:
	var out := hand.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool:
		var sa: int = DISPLAY_ORDER.find(suit(a))
		var sb: int = DISPLAY_ORDER.find(suit(b))
		if sa != sb:
			return sa < sb
		return rank(a) > rank(b))
	return out


static func count_suit(hand: Array, s: int) -> int:
	var n := 0
	for c in hand:
		if suit(c) == s:
			n += 1
	return n


## Cards that may be played. `trick` holds the cards already played to this trick, in order.
static func legal(hand: Array, trick: Array, broken: bool) -> Array:
	if hand.is_empty():
		return []
	if trick.is_empty():
		if broken:
			return hand.duplicate()
		var plain: Array = hand.filter(func(c: int) -> bool: return suit(c) != SPADE)
		return plain if not plain.is_empty() else hand.duplicate()
	var led := suit(trick[0])
	var follow: Array = hand.filter(func(c: int) -> bool: return suit(c) == led)
	return follow if not follow.is_empty() else hand.duplicate()


## Why a card cannot be played now, or "" if it can.
static func illegal_reason(hand: Array, trick: Array, broken: bool, c: int) -> String:
	if c in legal(hand, trick, broken):
		return ""
	if trick.is_empty():
		return I18n.t("Spades can't lead until one has been played on another suit.")
	return I18n.t("Follow %s while you hold one.") % SUIT_WORDS[suit(trick[0])]


## True when card a beats card b in a trick whose led suit is `led`.
static func beats(a: int, b: int, led: int) -> bool:
	var sa := suit(a)
	var sb := suit(b)
	if sa == sb:
		return rank(a) > rank(b)
	if sa == SPADE:
		return true
	if sb == SPADE:
		return false
	return sa == led and sb != led


## Index (0..n-1) of the card currently winning the trick.
static func winning_index(trick: Array) -> int:
	if trick.is_empty():
		return -1
	var led := suit(trick[0])
	var best := 0
	for i in range(1, trick.size()):
		if beats(trick[i], trick[best], led):
			best = i
	return best


## Seat that played the i-th card of a trick led by `leader`.
static func seat_of(leader: int, i: int) -> int:
	return (leader + i) % 4


## A team's contract: the sum of its non-Nil bids.
static func contract(bids: Array, t: int) -> int:
	var n := 0
	for s in [t, t + 2]:
		if int(bids[s]) > 0:
			n += int(bids[s])
	return n


## Tricks that count toward a team's contract (Nil bidders' tricks do not).
static func counted_tricks(bids: Array, tricks: Array, t: int) -> int:
	var n := 0
	for s in [t, t + 2]:
		if int(bids[s]) != NIL:
			n += int(tricks[s])
	return n


## Scores one hand for both teams. Returns {delta: [us, them], bags: [us, them],
## made: [bool, bool], lines: [[{text, pts}], [...]]}. `bags` is the bag count before.
static func score_hand(bids: Array, tricks: Array, bags: Array) -> Dictionary:
	var delta := [0, 0]
	var new_bags := [int(bags[0]), int(bags[1])]
	var made := [true, true]
	var lines := [[], []]
	for t in 2:
		var want := contract(bids, t)
		var got := counted_tricks(bids, tricks, t)
		var pts := 0
		var extra := 0
		if want > 0:
			if got >= want:
				pts += 10 * want
				extra += got - want
				lines[t].append({"text": I18n.t("Bid %d, took %d") % [want, got], "pts": 10 * want})
			else:
				pts -= 10 * want
				made[t] = false
				lines[t].append({"text": I18n.t("Bid %d, took %d · set") % [want, got], "pts": -10 * want})
		for s in [t, t + 2]:
			if int(bids[s]) != NIL:
				continue
			var nil_ok: bool = int(tricks[s]) == 0
			var who := seat_word(s)
			pts += NIL_POINTS if nil_ok else -NIL_POINTS
			if not nil_ok:
				made[t] = false
			lines[t].append({"text": I18n.t("Nil by %s %s") % [who, I18n.t("made") if nil_ok else I18n.t("broken")],
				"pts": NIL_POINTS if nil_ok else -NIL_POINTS})
			extra += int(tricks[s])
		if extra > 0:
			pts += extra
			lines[t].append({"text": (I18n.t("%d bag") if extra == 1 else I18n.t("%d bags")) % extra, "pts": extra})
		new_bags[t] += extra
		while new_bags[t] >= BAG_LIMIT:
			new_bags[t] -= BAG_LIMIT
			pts -= BAG_PENALTY
			lines[t].append({"text": I18n.t("10 bags"), "pts": -BAG_PENALTY})
		delta[t] = pts
	return {"delta": delta, "bags": new_bags, "made": made, "lines": lines}


static func seat_word(s: int) -> String:
	return [I18n.t("you"), I18n.t("West"), I18n.t("Partner"), "East"][s]


## Winning team index, or -1 while the game goes on (a tie at or above the target plays on).
static func winner(scores: Array, target: int) -> int:
	if maxi(int(scores[0]), int(scores[1])) < target or int(scores[0]) == int(scores[1]):
		return -1
	return 0 if int(scores[0]) > int(scores[1]) else 1
