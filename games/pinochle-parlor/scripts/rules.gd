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
    var run=2
    for r in range(1,6):
        run=mini(run,count_card(hand,trump,r))
    if run>0:
        points+=run*150
        lines.append("Trump run %d" % (run*150))
    for s in range(4):
        var n=mini(count_card(hand,s,2),count_card(hand,s,3))
        if s==trump:
            n-=run
        if n>0:
            var p=n*(40 if s==trump else 20)
            points+=p
            lines.append("Marriage %d" % p)
    for r in [5,3,2,1]:
        var n=2
        for s in range(4):
            n=mini(n,count_card(hand,s,r))
        if n>0:
            var unit=100 if r==5 else (80 if r==3 else (60 if r==2 else 40))
            points+=n*unit
            lines.append("Arounds %d" % (n*unit))
    var p=mini(count_card(hand,2,1),count_card(hand,3,2))*40
    if p>0:
        points+=p
        lines.append("Pinochle %d" % p)
    var nine=count_card(hand,trump,0)*10
    if nine>0:
        points+=nine
        lines.append("Trump nine %d" % nine)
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
