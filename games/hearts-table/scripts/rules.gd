extends RefCounted
## Hearts Table rules: four-player Hearts, every seat for itself. Pure functions.
## Words the player reads (seat names, pass words, card names, reasons) go through I18n.
## House rules (README): pass three cards left, right, across, then a hold hand;
## the two of clubs leads the first trick; no heart or queen of spades on the
## first trick unless a hand holds nothing else; hearts cannot be led until a
## heart has been played, unless a hand holds only hearts. Each heart is 1 point
## and the queen of spades 13. Taking all 26 shoots the moon: everyone else takes
## 26 instead. At the end of a hand where someone reaches the target (100, or 50
## in a short game) the lowest score wins; a tie for lowest plays on.
## Seats run clockwise: 0 You (south), 1 West, 2 North, 3 East.
## Cards are ints 0..51: suit = c / 13 (clubs, diamonds, hearts, spades),
## rank = c % 13 (0 is the two, 12 is the ace).

const I18n = preload("res://scripts/i18n.gd")
const SUITS := ["C", "D", "H", "S"]
const RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const GLYPHS := ["♣", "♦", "♥", "♠"]
const SUIT_WORDS := ["clubs", "diamonds", "hearts", "spades"]
const RANK_WORDS := ["two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
	"jack", "queen", "king", "ace"]
const CLUB := 0
const DIAMOND := 1
const HEART := 2
const SPADE := 3
const TWO_CLUBS := 0
const QUEEN_SPADES := 49
const MOON := 26
const PASS_COUNT := 3
const LEFT := 0
const RIGHT := 1
const ACROSS := 2
const HOLD := 3
# Hand display order: alternate colours (spades, hearts, clubs, diamonds).
const DISPLAY_ORDER := [3, 2, 0, 1]


static func suit(c: int) -> int:
	return c / 13


static func rank(c: int) -> int:
	return c % 13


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


## The card as the table's accessibility names say it: "Queen of spades", "7 of hearts".
static func card_name(c: int) -> String:
	var named := {12: "Ace", 11: "King", 10: "Queen", 9: "Jack"}
	var rank_text: String = I18n.t(named[rank(c)]) if named.has(rank(c)) else str(rank(c) + 2)
	return I18n.t("%s of %s") % [rank_text, I18n.t(SUIT_WORDS[suit(c)])]


static func seat_word(s: int) -> String:
	return I18n.t(["You", "West", "North", "East"][s])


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


static func points_of(c: int) -> int:
	if c == QUEEN_SPADES:
		return 13
	return 1 if suit(c) == HEART else 0


static func trick_points(cards: Array) -> int:
	var n := 0
	for c in cards:
		n += points_of(c)
	return n


## Moon watch: the seat that has taken every point card so far this hand, with at
## least MOON_WATCH_HEARTS hearts, while no other seat has any point card. Returns that
## seat, or -1. The queen alone is not a moon run: in 400 seeded hands a 10-point line
## fired in 42% of hands; five hearts fires in 7.5% and still flags every shot.
const MOON_WATCH_HEARTS := 5


static func moon_watch(won: Array) -> int:
	var holder := -1
	for s in 4:
		if trick_points(won[s]) == 0:
			continue
		if holder >= 0:
			return -1
		holder = s
	if holder < 0 or (won[holder] as Array).filter(func(c: int) -> bool: return suit(c) == HEART).size() < MOON_WATCH_HEARTS:
		return -1
	return holder


## Passing direction for a hand number (0-based): left, right, across, hold.
static func pass_dir(hand_no: int) -> int:
	return hand_no % 4


static func pass_target(seat: int, dir: int) -> int:
	match dir:
		LEFT:
			return (seat + 1) % 4
		RIGHT:
			return (seat + 3) % 4
		ACROSS:
			return (seat + 2) % 4
	return seat


static func pass_word(dir: int) -> String:
	return I18n.t(["left", "right", "across", "hold"][dir])


## The seat holding the two of clubs leads the first trick.
static func first_leader(hands: Array) -> int:
	for s in 4:
		if TWO_CLUBS in hands[s]:
			return s
	return 0


## Cards that may be played. `trick` holds the cards already played to this trick,
## `broken` is true once a heart has been played, `first` is true on the first trick.
static func legal(hand: Array, trick: Array, broken: bool, first: bool) -> Array:
	if hand.is_empty():
		return []
	if trick.is_empty():
		if first and TWO_CLUBS in hand:
			return [TWO_CLUBS]
		if broken:
			return hand.duplicate()
		var plain: Array = hand.filter(func(c: int) -> bool: return suit(c) != HEART)
		return plain if not plain.is_empty() else hand.duplicate()
	var led := suit(trick[0])
	var follow: Array = hand.filter(func(c: int) -> bool: return suit(c) == led)
	if not follow.is_empty():
		return follow
	if first:
		var safe: Array = hand.filter(func(c: int) -> bool: return points_of(c) == 0)
		if not safe.is_empty():
			return safe
	return hand.duplicate()


## Why a card cannot be played now, or "" if it can.
static func illegal_reason(hand: Array, trick: Array, broken: bool, first: bool, c: int) -> String:
	if c in legal(hand, trick, broken, first):
		return ""
	if trick.is_empty():
		if first:
			return I18n.t("The two of clubs leads the first trick.")
		return I18n.t("Hearts can't lead until one has been played.")
	if suit(c) != suit(trick[0]) and count_suit(hand, suit(trick[0])) > 0:
		return I18n.t("Follow %s while you hold one.") % I18n.t(SUIT_WORDS[suit(trick[0])])
	return I18n.t("No points on the first trick.")


## True when card a beats card b in a trick whose led suit is `led`. No trumps.
static func beats(a: int, b: int, led: int) -> bool:
	if suit(a) == suit(b):
		return rank(a) > rank(b)
	return suit(a) == led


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


## Scores one hand from the points each seat took. Returns {delta: [4], moon: seat
## or -1, lines: [[{text, pts}] x4]}.
static func score_hand(taken: Array) -> Dictionary:
	var delta := [0, 0, 0, 0]
	var lines := [[], [], [], []]
	var moon := -1
	for s in 4:
		if int(taken[s]) == MOON:
			moon = s
	for s in 4:
		if moon >= 0:
			delta[s] = 0 if s == moon else MOON
			lines[s].append({"text": "Shot the moon" if s == moon else "%s shot the moon" % seat_word(moon),
				"pts": delta[s]})
		else:
			delta[s] = int(taken[s])
			lines[s].append({"text": "Took %d" % delta[s], "pts": delta[s]})
	return {"delta": delta, "moon": moon, "lines": lines}


## The winning seat (lowest score) once anyone has reached the target, or -1 while
## the game goes on (including a tie for lowest).
static func winner(scores: Array, target: int) -> int:
	var hi := -999999
	var lo := 999999
	var best := -1
	var tie := false
	for s in 4:
		var v := int(scores[s])
		hi = maxi(hi, v)
		if v < lo:
			lo = v
			best = s
			tie = false
		elif v == lo:
			tie = true
	if hi < target or tie:
		return -1
	return best


## Place (1-4) of each seat by score, lowest first; ties share a place.
static func places(scores: Array) -> Array:
	var out := []
	for s in 4:
		var p := 1
		for o in 4:
			if int(scores[o]) < int(scores[s]):
				p += 1
		out.append(p)
	return out
