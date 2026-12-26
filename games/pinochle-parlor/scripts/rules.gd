extends RefCounted
const SUITS=["C","D","H","S"]
const RANKS=["9","J","Q","K","10","A"]
const VALUES=[0,2,3,4,10,11]
static func suit(c: int) -> int:
    return (c/12)
static func rank(c: int) -> int:
    return (c%12)/2
static func name_card(c: int) -> String:
    return RANKS[rank(c)]+" "+SUITS[suit(c)]
static func deck() -> Array:
    var d: Array=[]
    for c in range(48):
        d.append(c)
    return d
static func beats(c: int,lead: int,trump: int) -> bool:
    if suit(c)==suit(lead):
        return rank(c)>rank(lead)
    return suit(c)==trump and suit(lead)!=trump
static func legal(hand: Array,lead: int,trump: int,closed: bool) -> Array:
    if lead<0 or not closed:
        return hand.duplicate()
    var follow: Array=[]
    var higher: Array=[]
    var trumps: Array=[]
    for c in hand:
        if suit(c)==suit(lead):
            follow.append(c)
            if beats(c,lead,trump):
                higher.append(c)
        if suit(c)==trump:
            trumps.append(c)
    if not higher.is_empty():
        return higher
    if not follow.is_empty():
        return follow
    if not trumps.is_empty():
        return trumps
    return hand.duplicate()
static func count_card(hand: Array,s: int,r: int) -> int:
    var n=0
    for c in hand:
        if suit(c)==s and rank(c)==r:
            n+=1
    return n
static func meld(hand: Array,trump: int) -> Dictionary:
    var points=0
    var lines: Array[String]=[]
    var glyphs=["clubs","diamonds","hearts","spades"] # words: no bundled font has the suit symbols
    var run=2
    for r in range(1,6):
        run=mini(run,count_card(hand,trump,r))
    if run>0:
        points+=run*150
        if run==2:
            lines.append("Double trump run · %d" % (run*150))
        else:
            lines.append("Trump run (A 10 K Q J %s) · %d" % [glyphs[trump],run*150])
    for s in range(4):
        var n=mini(count_card(hand,s,2),count_card(hand,s,3))
        if s==trump:
            n-=run
        if n>0:
            var p=n*(40 if s==trump else 20)
            points+=p
            var text: String
            if s==trump:
                text = "Two royal marriages (K Q %s) · %d" if n==2 else "Royal marriage (K Q %s) · %d"
            else:
                text = "Two marriages (K Q %s) · %d" if n==2 else "Marriage (K Q %s) · %d"
            lines.append(text % [glyphs[s],p])
    var around_words=["","jacks","queens","kings","","aces"]
    for r in [5,3,2,1]:
        var n=2
        for s in range(4):
            n=mini(n,count_card(hand,s,r))
        if n>0:
            var unit=100 if r==5 else (80 if r==3 else (60 if r==2 else 40))
            points+=n*unit
            var word: String = around_words[r]
            if n==2:
                lines.append("Double %s around · %d" % [word,n*unit])
            else:
                lines.append("%s around · %d" % [word.capitalize(),n*unit])
    var pn=mini(count_card(hand,1,1),count_card(hand,3,2))
    var p=pn*40
    if p>0:
        points+=p
        var pin_text: String = "Two pinochles (J diamonds Q spades) · %d" if pn==2 else "Pinochle (J diamonds Q spades) · %d"
        lines.append(pin_text % p)
    var nine=count_card(hand,trump,0)*10
    if nine>0:
        points+=nine
        var nine_text: String = "Two trump nines · %d" if nine==20 else "Trump nine · %d"
        lines.append(nine_text % nine)
    return {"points":points,"lines":lines}
static func cpu_play(hand: Array,lead: int,trump: int,closed: bool) -> int:
    var options=legal(hand,lead,trump,closed)
    if options.is_empty():
        return -1
    var best=options[0]
    var best_cost=1000
    for c in options:
        var cost=rank(c)+(5 if suit(c)==trump else 0)
        if lead>=0 and beats(c,lead,trump):
            cost-=20
        if cost<best_cost:
            best=c
            best_cost=cost
    return best

## Calm, deterministic hint for the player. Ties go to the lowest card id.
static func suggest(hand: Array, lead: int, trump: int, closed: bool) -> Dictionary:
    if hand.is_empty():
        return {"card": -1, "why": ""}
    var options: Array = legal(hand, lead, trump, closed)
    if options.is_empty():
        options = hand.duplicate()
    if lead >= 0:
        var stake: int = VALUES[rank(lead)]
        var winners: Array = []
        for c in options:
            if beats(c, lead, trump):
                winners.append(c)
        if not winners.is_empty() and (stake >= 10 or closed):
            return {"card": _cheapest(winners, trump), "why": "win"}
        return {"card": _cheapest(options, trump), "why": "throw"}
    if not closed:
        var plain: Array = []
        for c in options:
            if suit(c) != trump:
                plain.append(c)
        if plain.is_empty():
            plain = options
        return {"card": _lowest_value(plain), "why": "lead_low"}
    var aces: Array = []
    for c in options:
        if rank(c) == 5 and suit(c) != trump:
            aces.append(c)
    if not aces.is_empty():
        return {"card": _lowest_id(aces), "why": "lead_ace"}
    return {"card": _cheapest(options, trump), "why": "lead_low"}


static func suggest_text(why: String, card_words: String) -> String:
    if why == "win":
        return "Take this trick with the %s." % card_words
    if why == "throw":
        return "Keep your counters: play the %s." % card_words
    if why == "lead_low":
        return "Lead low with the %s and see what the Host does." % card_words
    if why == "lead_ace":
        return "Lead the %s; only a trump can beat it now." % card_words
    return ""


static func _cheapest(cards: Array, trump: int) -> int:
    var best := -1
    var best_cost := 1000000
    for c in cards:
        var cost: int = VALUES[rank(c)] + (20 if suit(c) == trump else 0)
        if cost < best_cost or (cost == best_cost and c < best):
            best = c
            best_cost = cost
    return best


static func _lowest_value(cards: Array) -> int:
    var best := -1
    var best_cost := 1000000
    for c in cards:
        var cost: int = VALUES[rank(c)]
        if cost < best_cost or (cost == best_cost and c < best):
            best = c
            best_cost = cost
    return best


static func _lowest_id(cards: Array) -> int:
    var best := -1
    for c in cards:
        if best < 0 or c < best:
            best = c
    return best
