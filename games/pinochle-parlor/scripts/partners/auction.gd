extends RefCounted
## Four-handed single-deck partnership pinochle with bidding. Pure rules: every function
## takes a state Dictionary and returns a new one; nothing is changed in place.
## Seats run clockwise: 0 you, 1 left, 2 your partner, 3 right. Side 0 is seats 0 and 2.
## Table rules used here are listed in README.md and in the "?" sheet.

const R = preload("res://scripts/rules.gd")

const SEATS := 4
const HAND := 12
const MIN_BID := 200
const STEP := 10
const MAX_BID := 900
const GAME := 1000
const LAST_TRICK := 10
const HAND_POINTS := 250
const PHASES := ["bid", "trump", "meld", "play", "over"]
## Doubles are worth more than two singles at a partnership table.
const DOUBLE_RUN := 1500
const DOUBLE_AROUND := {5: 1000, 3: 800, 2: 600, 1: 400}
const AROUND := {5: 100, 3: 80, 2: 60, 1: 40}
const AROUND_WORD := {5: "aces", 3: "kings", 2: "queens", 1: "jacks"}
const DOUBLE_PINOCHLE := 300
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]


static func side(seat: int) -> int:
	return seat % 2


static func next(seat: int) -> int:
	return (seat + 1) % SEATS


# ── dealing ─────────────────────────────────────────────────────────────────
static func new_game(first_dealer: int, rng: RandomNumberGenerator) -> Dictionary:
	return deal({"score": [0, 0], "hand_no": 0, "dealer": posmod(first_dealer - 1, SEATS)}, rng)


## The next hand of a game: the deal passes to the left.
static func deal(prev: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var d: Array = R.deck()
	for i in range(d.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	var hands: Array = []
	for s in SEATS:
		hands.append(sorted_hand(d.slice(s * HAND, (s + 1) * HAND)))
	return from_hands(hands, next(int(prev["dealer"])), prev["score"], int(prev["hand_no"]) + 1)


static func from_hands(hands: Array, dealer: int, score: Array, hand_no: int) -> Dictionary:
	return {"phase": "bid", "hands": hands, "dealer": dealer, "turn": next(dealer),
		"bids": [-1, -1, -1, -1], "high": 0, "bidder": -1, "trump": -1,
		"melds": [0, 0, 0, 0], "meld_lines": [[], [], [], []], "meld_cards": [[], [], [], []],
		"trick": [], "trick_seats": [], "played": [], "taken": [0, 0], "won": [0, 0],
		"last": {}, "score": score.duplicate(), "hand_no": hand_no, "result": {}}


static func sorted_hand(cards: Array) -> Array:
	var out := cards.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool:
		# clubs, diamonds, spades, hearts: neighbouring suits alternate in colour
		var sa: int = [0, 1, 3, 2][R.suit(a)]
		var sb: int = [0, 1, 3, 2][R.suit(b)]
		if sa != sb:
			return sa < sb
		return a > b if R.rank(a) == R.rank(b) else R.rank(a) > R.rank(b))
	return out


# ── bidding ─────────────────────────────────────────────────────────────────
static func least_bid(st: Dictionary) -> int:
	return MIN_BID if int(st["high"]) == 0 else int(st["high"]) + STEP


static func can_bid(st: Dictionary, seat: int, amount: int) -> bool:
	return st["phase"] == "bid" and st["turn"] == seat and amount >= least_bid(st) \
		and amount <= MAX_BID and amount % STEP == 0


## `amount` 0 passes. A seat that passed is out of the auction. When three seats pass and
## nobody has bid, the dealer must take it for the least bid.
static func bid(st: Dictionary, seat: int, amount: int) -> Dictionary:
	if st["phase"] != "bid" or st["turn"] != seat or (amount != 0 and not can_bid(st, seat, amount)):
		return st
	var out := st.duplicate(true)
	out["bids"][seat] = amount
	if amount > 0:
		out["high"] = amount
		out["bidder"] = seat
	var still: Array = []
	for s in SEATS:
		if out["bids"][s] != 0:
			still.append(s)
	if still.size() == 1:
		if int(out["bidder"]) < 0:
			out["bidder"] = still[0]
			out["high"] = MIN_BID
			out["bids"][still[0]] = MIN_BID
			out["forced"] = true
		out["phase"] = "trump"
		out["turn"] = out["bidder"]
		return out
	var t := next(seat)
	while out["bids"][t] == 0:
		t = next(t)
	# The top bid came round again only when everyone else is out, handled above.
	out["turn"] = t
	return out


static func name_trump(st: Dictionary, seat: int, suit: int) -> Dictionary:
	if st["phase"] != "trump" or st["turn"] != seat or suit < 0 or suit > 3:
		return st
	var out := st.duplicate(true)
	out["trump"] = suit
	for s in SEATS:
		var m := meld(out["hands"][s], suit)
		out["melds"][s] = m["points"]
		out["meld_lines"][s] = m["lines"]
		out["meld_cards"][s] = m["cards"]
	out["phase"] = "meld"
	return out


static func start_play(st: Dictionary) -> Dictionary:
	if st["phase"] != "meld":
		return st
	var out := st.duplicate(true)
	out["phase"] = "play"
	out["turn"] = out["bidder"]
	return out


# ── meld ────────────────────────────────────────────────────────────────────
static func _of(hand: Array, suit: int, rank: int) -> Array:
	return hand.filter(func(c: int) -> bool: return R.suit(c) == suit and R.rank(c) == rank)


## {points, lines: [{text, points}], cards: the cards laid down}
static func meld(hand: Array, trump: int) -> Dictionary:
	var points := 0
	var lines: Array = []
	var cards := {}
	var run := 2
	for r in range(1, 6):
		run = mini(run, _of(hand, trump, r).size())
	if run > 0:
		var p := DOUBLE_RUN if run == 2 else 150
		points += p
		lines.append({"text": "Double run in trump" if run == 2 else "Run in trump", "points": p})
		for r in range(1, 6):
			for c in _of(hand, trump, r).slice(0, run):
				cards[c] = true
	var suits := [trump]
	for s in 4:
		if s != trump:
			suits.append(s)
	for s in suits:
		var pairs := mini(_of(hand, s, 2).size(), _of(hand, s, 3).size())
		if s == trump:
			pairs -= run
		if pairs <= 0:
			continue
		var p := pairs * (40 if s == trump else 20)
		points += p
		var word := "Royal marriage" if s == trump else "Marriage in %s" % SUIT_WORD[s]
		if pairs == 2:
			word = "Two royal marriages" if s == trump else "Two marriages in %s" % SUIT_WORD[s]
		lines.append({"text": word, "points": p})
		for r in [2, 3]:
			for c in _of(hand, s, r).slice(0, pairs + (run if s == trump else 0)):
				cards[c] = true
	for r in [5, 3, 2, 1]:
		var n := 2
		for s in 4:
			n = mini(n, _of(hand, s, r).size())
		if n > 0:
			var p: int = DOUBLE_AROUND[r] if n == 2 else AROUND[r]
			points += p
			lines.append({"text": ("Double %s around" if n == 2 else "%s around") % (AROUND_WORD[r] if n == 2 else AROUND_WORD[r].capitalize()), "points": p})
			for s in 4:
				for c in _of(hand, s, r).slice(0, n):
					cards[c] = true
	var pin := mini(_of(hand, 1, 1).size(), _of(hand, 3, 2).size())
	if pin > 0:
		var p := DOUBLE_PINOCHLE if pin == 2 else 40
		points += p
		lines.append({"text": "Double pinochle" if pin == 2 else "Pinochle", "points": p})
		for c in _of(hand, 1, 1).slice(0, pin) + _of(hand, 3, 2).slice(0, pin):
			cards[c] = true
	var nines := _of(hand, trump, 0)
	if not nines.is_empty():
		points += nines.size() * 10
		lines.append({"text": "Two trump nines" if nines.size() == 2 else "Trump nine", "points": nines.size() * 10})
		for c in nines:
			cards[c] = true
	return {"points": points, "lines": lines, "cards": cards.keys()}


# ── tricks ──────────────────────────────────────────────────────────────────
## Index of the winning card. Of two equal cards the first one played wins.
static func winning(trick: Array, trump: int) -> int:
	var best := 0
	for i in range(1, trick.size()):
		if R.beats(trick[i], trick[best], trump):
			best = i
	return best


## Follow suit and beat the best card if you can; with none of the suit, trump, and
## over-trump if you can; otherwise anything.
static func legal(hand: Array, trick: Array, trump: int) -> Array:
	if trick.is_empty():
		return hand.duplicate()
	var led := R.suit(trick[0])
	var top: int = trick[winning(trick, trump)]
	var follow := hand.filter(func(c: int) -> bool: return R.suit(c) == led)
	if follow.is_empty():
		follow = hand.filter(func(c: int) -> bool: return R.suit(c) == trump)
	if follow.is_empty():
		return hand.duplicate()
	var over := follow.filter(func(c: int) -> bool: return R.beats(c, top, trump))
	return follow if over.is_empty() else over


static func points_in(cards: Array) -> int:
	var n := 0
	for c in cards:
		n += int(R.VALUES[R.rank(c)])
	return n


static func play(st: Dictionary, seat: int, card: int) -> Dictionary:
	if st["phase"] != "play" or st["turn"] != seat or not card in legal(st["hands"][seat], st["trick"], st["trump"]) \
			or not card in st["hands"][seat]:
		return st
	var out := st.duplicate(true)
	out["hands"][seat].erase(card)
	out["trick"].append(card)
	out["trick_seats"].append(seat)
	out["turn"] = next(seat)
	if out["trick"].size() < SEATS:
		return out
	var w: int = out["trick_seats"][winning(out["trick"], out["trump"])]
	var pts := points_in(out["trick"])
	var ended: bool = out["hands"][seat].is_empty()
	if ended:
		pts += LAST_TRICK
	out["taken"][side(w)] += pts
	out["won"][side(w)] += 1
	out["played"].append_array(out["trick"])
	out["last"] = {"cards": out["trick"], "seats": out["trick_seats"], "winner": w, "points": pts}
	out["trick"] = []
	out["trick_seats"] = []
	out["turn"] = w
	if ended:
		out["result"] = settle(out)
		out["score"] = out["result"]["score"]
		out["phase"] = "over"
	return out


## Meld counts only for a side that took a trick. The bidding side scores everything if it
## reaches its bid and loses the bid if it does not; the other side always scores.
static func settle(st: Dictionary) -> Dictionary:
	var bs := side(st["bidder"])
	var melds := [st["melds"][0] + st["melds"][2], st["melds"][1] + st["melds"][3]]
	var gain := [0, 0]
	for s in 2:
		if st["won"][s] == 0:
			melds[s] = 0
		gain[s] = melds[s] + st["taken"][s]
	var made: bool = gain[bs] >= int(st["high"])
	if not made:
		gain[bs] = -int(st["high"])
	var score := [st["score"][0] + gain[0], st["score"][1] + gain[1]]
	var winner := -1
	if score[bs] >= GAME:
		winner = bs
	elif score[1 - bs] >= GAME:
		winner = 1 - bs
	return {"made": made, "side": bs, "meld": melds, "gain": gain, "score": score, "winner": winner}


# ── saved games ─────────────────────────────────────────────────────────────
## A state read from disk, or {} when anything in it is wrong.
static func restore(v: Variant) -> Dictionary:
	if not v is Dictionary or not v.get("phase") in PHASES:
		return {}
	var hands: Array = []
	var held := {}
	if not v.get("hands") is Array or v["hands"].size() != SEATS:
		return {}
	for h in v["hands"]:
		var cards: Variant = _ints(h, HAND, 0, 47)
		if cards == null or not _new_cards(cards, held):
			return {}
		hands.append(cards)
	var trick: Variant = _ints(v.get("trick"), SEATS - 1, 0, 47)
	var seats: Variant = _ints(v.get("trick_seats"), SEATS - 1, 0, 3)
	var played: Variant = _ints(v.get("played"), 48, 0, 47)
	if trick == null or seats == null or played == null or trick.size() != seats.size():
		return {}
	if not _new_cards(trick, held) or not _new_cards(played, held) or held.size() != 48 or played.size() % SEATS != 0:
		return {}
	var nums := {}
	for k in [["bids", 4, -1, MAX_BID], ["melds", 4, 0, 5000], ["taken", 2, 0, HAND_POINTS], ["won", 2, 0, HAND], ["score", 2, -100000, 100000]]:
		var got: Variant = _ints(v.get(k[0]), k[1], k[2], k[3])
		if got == null or got.size() != k[1]:
			return {}
		nums[k[0]] = got
	var ones := {}
	for k in [["dealer", 0, 3], ["turn", 0, 3], ["high", 0, MAX_BID], ["bidder", -1, 3], ["trump", -1, 3], ["hand_no", 1, 100000]]:
		var got: Variant = _ints([v.get(k[0])], 1, k[1], k[2])
		if got == null:
			return {}
		ones[k[0]] = got[0]
	var phase: String = v["phase"]
	var tricks_done: int = played.size() / SEATS
	if nums["won"][0] + nums["won"][1] != tricks_done or (phase != "bid" and ones["bidder"] < 0) \
			or (phase in ["meld", "play", "over"] and ones["trump"] < 0) \
			or (phase in ["bid", "trump", "meld"] and (tricks_done > 0 or not trick.is_empty())) \
			or (phase == "over") != (played.size() == 48):
		return {}
	if phase == "bid" and (nums["bids"][ones["turn"]] == 0 or nums["bids"].count(0) > 2):
		return {}
	if phase == "trump" and ones["turn"] != ones["bidder"]:
		return {}
	for i in seats.size():
		if seats[i] != (seats[0] + i) % SEATS:
			return {}
	if phase == "play":
		if not seats.is_empty() and ones["turn"] != next(seats[-1]):
			return {}
		for s in SEATS:
			if hands[s].size() != HAND - tricks_done - (1 if s in seats else 0):
				return {}
	elif phase != "over":
		for s in SEATS:
			if hands[s].size() != HAND:
				return {}
	var out := from_hands(hands, ones["dealer"], nums["score"], ones["hand_no"])
	out.merge(nums, true)
	out.merge(ones, true)
	out["phase"] = phase
	out["trick"] = trick
	out["trick_seats"] = seats
	out["played"] = played
	if v.get("forced") == true:
		out["forced"] = true
	if ones["trump"] >= 0:
		# Melds are worked out again from the twelve cards each seat was dealt.
		var owner := _dealt(v.get("dealt"), hands)
		if owner.is_empty():
			return {}
		for s in SEATS:
			var m := meld(owner[s], ones["trump"])
			out["melds"][s] = m["points"]
			out["meld_lines"][s] = m["lines"]
			out["meld_cards"][s] = m["cards"]
	var last: Variant = v.get("last")
	if last is Dictionary and not last.is_empty():
		var lc: Variant = _ints(last.get("cards"), 4, 0, 47)
		var ls: Variant = _ints(last.get("seats"), 4, 0, 3)
		var lw: Variant = _ints([last.get("winner"), last.get("points")], 2, 0, 60)
		if lc != null and ls != null and lw != null and lc.size() == 4 and ls.size() == 4 and lw[0] < 4:
			out["last"] = {"cards": lc, "seats": ls, "winner": lw[0], "points": lw[1]}
	if phase == "over":
		# The saved score already includes this hand.
		var res := settle(out)
		out["result"] = res
		out["result"]["score"] = out["score"].duplicate()
		var bs: int = res["side"]
		out["result"]["winner"] = bs if out["score"][bs] >= GAME else (1 - bs if out["score"][1 - bs] >= GAME else -1)
	return out


## What to write to disk: the state plus the dealt hands, which melds are read from.
static func to_save(st: Dictionary, dealt: Array) -> Dictionary:
	var out := st.duplicate(true)
	for k in ["meld_lines", "meld_cards", "result"]:
		out.erase(k)
	out["dealt"] = dealt
	return out


static func _dealt(v: Variant, hands: Array) -> Array:
	if not v is Array or v.size() != SEATS:
		return []
	var out: Array = []
	var seen := {}
	for s in SEATS:
		var cards: Variant = _ints(v[s], HAND, 0, 47)
		if cards == null or cards.size() != HAND or not _new_cards(cards, seen):
			return []
		for c in hands[s]:
			if not c in cards:
				return []
		out.append(cards)
	return out


static func _new_cards(cards: Array, held: Dictionary) -> bool:
	for c in cards:
		if held.has(c):
			return false
		held[c] = true
	return true


## Whole numbers in range (JSON reads every number as a float), or null.
static func _ints(v: Variant, max_n: int, lo: int, hi: int) -> Variant:
	if not v is Array or v.size() > max_n:
		return null
	var out: Array = []
	for x in v:
		if not (x is int or x is float) or x != floorf(x) or x < lo or x > hi:
			return null
		out.append(int(x))
	return out
