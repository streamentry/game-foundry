extends RefCounted
## The computer opponent: simple and readable. It takes the top discard only when the
## card joins a group, otherwise draws from the stock. It discards the card that
## leaves the least deadwood and knocks when that is low enough for the hand's stage.
## It plays from its own hand and the visible discard pile; it never reads your cards.

const R = preload("res://scripts/rules.gd")


## "discard" to take the upcard, else "stock".
static func draw_choice(st: Dictionary) -> String:
	var hand: Array = st["hands"][st["turn"]]
	var top: int = (st["discard"] as Array).back()
	return "discard" if R.joins_group(hand, top) else "stock"


## What to do with the 11 cards held: {card, knock}.
static func discard_choice(st: Dictionary) -> Dictionary:
	var who: int = st["turn"]
	var pick := R.best_discard(st["hands"][who], st["taken"])
	var dw: int = pick["dw"]
	var stock_left: int = (st["stock"] as Array).size()
	var knock := false
	if dw == 0:
		knock = true
	elif dw <= R.KNOCK_MAX:
		# Early on wait for a lean hand; late in the stock take what there is.
		var limit := 4 if stock_left > 20 else (7 if stock_left > 12 else R.KNOCK_MAX)
		knock = dw <= limit
	return {"card": pick["card"], "knock": knock and R.can_knock(st, who, pick["card"])}


## The best discard for a hand of 11, and why, in one plain sentence (used for hints).
static func discard_hint(st: Dictionary, who: int) -> Dictionary:
	var pick := R.best_discard(st["hands"][who], st["taken"])
	var card: int = pick["card"]
	var dw: int = pick["dw"]
	var why := "Discard the %s: you keep %d deadwood, the lowest you can reach." % [R.name_of(card), dw]
	if dw == 0:
		why = "Discard the %s and every card you keep is in a group. That is gin." % R.name_of(card)
	elif dw <= R.KNOCK_MAX:
		why = "Discard the %s to knock: you keep %d deadwood, which is 10 or less." % [R.name_of(card), dw]
	return {"card": card, "dw": dw, "why": why}


## Which pile to draw from, and why.
static func draw_hint(st: Dictionary, who: int) -> Dictionary:
	var hand: Array = st["hands"][who]
	var top: int = (st["discard"] as Array).back()
	if R.joins_group(hand, top):
		return {"from": "discard", "why": "Take the %s: it joins a group in your hand." % R.name_of(top)}
	return {"from": "stock", "why": "The %s does not help a group. Draw from the stock." % R.name_of(top)}
