extends RefCounted
## Every sentence the partners room says. Status lines stay within ten words.

const R = preload("res://scripts/rules.gd")
const A = preload("res://scripts/partners/auction.gd")

const SEAT := ["You", "Left", "Partner", "Right"]
const SEAT_LONG := ["You", "Player on your left", "Your partner", "Player on your right"]
const RANK := ["nine", "jack", "queen", "king", "ten", "ace"]
const COACH := ["bid", "meld", "play"]


static func card(c: int) -> String:
	return "%s of %s" % [RANK[R.rank(c)], A.SUIT_WORD[R.suit(c)]]


static func coach_line(step: int, st: Dictionary) -> String:
	if step == 0 and st["phase"] == "bid":
		return "Bid what your side can score, or pass."
	if step <= 1 and st["phase"] == "meld":
		return "Raised cards score now. Tap Play."
	if step <= 2 and st["phase"] == "play":
		return "Aces, tens and kings score. Tap a bright card."
	return ""


static func status(st: Dictionary) -> String:
	var t: int = st["turn"]
	match st["phase"]:
		"bid":
			return "Your bid" if t == 0 else "%s is thinking" % SEAT[t]
		"trump":
			return "Name your trump suit" if t == 0 else "%s names trump" % SEAT[t]
		"meld":
			return "Your side melds %d, theirs %d" % [st["melds"][0] + st["melds"][2], st["melds"][1] + st["melds"][3]]
		"play":
			if t != 0:
				return "%s to play" % SEAT[t]
			return "Your lead" if st["trick"].is_empty() else "Your turn"
	return "Hand over"


static func seat_note(st: Dictionary, s: int) -> String:
	match st["phase"]:
		"bid", "trump":
			var b: int = st["bids"][s]
			if b > 0:
				return "Bid %d" % b
			if b == 0:
				return "Pass"
			return "Dealer" if int(st["dealer"]) == s else "…"
		"meld":
			return "Meld %d" % st["melds"][s]
	return "Bid %d" % st["high"] if int(st["bidder"]) == s else "Meld %d" % st["melds"][s]


static func called(s: int, n: int) -> String:
	if s == 0:
		return "You bid %d." % n if n > 0 else "You pass."
	return "%s bids %d." % [SEAT[s], n] if n > 0 else "%s passes." % SEAT[s]


static func won_bid(st: Dictionary) -> String:
	var b: int = st["bidder"]
	if st.get("forced", false):
		return "All passed. You dealt, so you bid %d." % A.MIN_BID if b == 0 else "All passed. %s dealt and bids %d." % [SEAT[b], A.MIN_BID]
	return "Your bid. Name your trump suit." if b == 0 else "%s wins the bid at %d." % [SEAT[b], st["high"]]


static func named(st: Dictionary) -> String:
	var b: int = st["bidder"]
	return "%s %s." % ["You named" if b == 0 else "%s named" % SEAT[b], A.SUIT_WORD[st["trump"]]]


static func trick_won(last: Dictionary) -> String:
	var w: int = last["winner"]
	return "%s the trick: %d." % ["You take" if w == 0 else "%s takes" % SEAT[w], last["points"]]


static func not_yet(st: Dictionary) -> String:
	match st["phase"]:
		"bid": return "Bidding comes first."
		"trump": return "Trump comes first."
		"meld": return "Tap Play to start."
	return "Wait for %s." % ("your partner" if int(st["turn"]) == 2 else SEAT[st["turn"]])


## Why a card may not be played, in the words of the rule that forbids it.
static func refuse(st: Dictionary, legal: Array) -> String:
	var led: int = R.suit(st["trick"][0])
	var follows: bool = R.suit(legal[0]) == led
	var top: int = st["trick"][A.winning(st["trick"], st["trump"])]
	var beats := R.beats(legal[0], top, st["trump"])
	if follows:
		return "Beat the %s if you can." % card(top) if beats else "Follow %s." % A.SUIT_WORD[led]
	if beats and R.suit(top) == st["trump"]:
		return "No %s, so beat the trump." % A.SUIT_WORD[led]
	return "No %s, so play a trump." % A.SUIT_WORD[led]


static func bid_hint(n: int) -> String:
	return "Try %d." % n if n > 0 else "Try a pass."


static func bid_why(v: Dictionary, n: int, st: Dictionary) -> String:
	var worth := "With %s as trump you meld %d and your side takes about %d in tricks. A partner adds about 30, so this hand is worth about %d." % [
		A.SUIT_WORD[v["suit"]], v["meld"], v["tricks"], v["total"]]
	if n > 0:
		return worth
	if int(st["bidder"]) == 2:
		return worth + " Your partner already holds the bid, so let it stand."
	var least := A.least_bid(st)
	if int(v["total"]) >= least:
		return worth + " The next bid is %d, which leaves nothing to spare." % least
	return worth + " The next bid is %d." % least


static func card_why(pick: Dictionary) -> String:
	var c := card(pick["card"])
	match pick["why"]:
		"only": return "The %s is the only card you may play." % c
		"feed":
			if int(R.VALUES[R.rank(pick["card"])]) == 0:
				return "Your side is winning this trick, and the %s costs you nothing." % c
			return "Your side is winning this trick, so give it points with the %s." % c
		"back": return "Your partner is winning so far but may still be beaten, so risk only the %s." % c
		"low": return "You cannot win this trick, so the %s gives away the least." % c
		"take": return "You play last, and the %s takes the trick." % c
		"boss": return "No card still out in its suit is higher than the %s." % c
		"force": return "You must beat the best card if you can; the %s is the cheapest way." % c
		"draw": return "The %s pulls trumps from the other side while you hold the best one." % c
		"cash": return "No card still out in its suit is higher than the %s." % c
	return "Leading the %s risks little, and you keep your better cards for later." % c
