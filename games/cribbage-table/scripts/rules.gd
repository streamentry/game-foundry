extends RefCounted
const SUITS=["C","D","H","S"]
const RANKS=["A","2","3","4","5","6","7","8","9","10","J","Q","K"]
static func rank(c: int) -> int:
    return c%13+1
static func suit(c: int) -> int:
    return c/13
static func value(c: int) -> int:
    return mini(10,rank(c))
static func name_card(c: int) -> String:
    return RANKS[rank(c)-1]+" "+SUITS[suit(c)]
static func deck() -> Array:
    var d: Array=[]
    for c in range(52):
        d.append(c)
    return d
static func legal(cards: Array,total: int) -> Array:
    var a: Array=[]
    for c in cards:
        if total+value(c)<=31:
            a.append(c)
    return a
static func peg_points(seq: Array,c: int,total: int) -> int:
    var t=total+value(c)
    if t>31:
        return -1
    var pts=2 if t==15 or t==31 else 0
    var same=1
    for i in range(seq.size()-1,-1,-1):
        if rank(seq[i])!=rank(c):
            break
        same+=1
    pts+=same*(same-1)
    var all=seq+[c]
    for length in range(all.size(),2,-1):
        var rs: Array=[]
        for i in range(all.size()-length,all.size()):
            rs.append(rank(all[i]))
        rs.sort()
        var consecutive=true
        for j in range(1,rs.size()):
            if rs[j]!=rs[j-1]+1:
                consecutive=false
                break
        if consecutive:
            pts+=length
            break
    return pts
static func hand_points(hand: Array,starter: int,crib: bool=false) -> Dictionary:
    if hand.size()!=4 or starter<0 or starter>51:
        return {"total":0}
    var a=hand+[starter]
    var fifteen=0
    var pairs=0
    var runs=0
    var longest=0
    for mask in range(1,32):
        var sum=0
        var ranks: Array=[]
        for i in range(5):
            if mask & (1<<i):
                sum+=value(a[i])
                ranks.append(rank(a[i]))
        if sum==15:
            fifteen+=2
        if ranks.size()==2 and ranks[0]==ranks[1]:
            pairs+=2
        if ranks.size()>=3:
            ranks.sort()
            var consecutive=true
            for j in range(1,ranks.size()):
                if ranks[j]!=ranks[j-1]+1:
                    consecutive=false
                    break
            if consecutive:
                if ranks.size()>longest:
                    longest=ranks.size()
                    runs=0
                if ranks.size()==longest:
                    runs+=longest
    var flush=0
    var same=true
    for c in hand:
        same=same and suit(c)==suit(hand[0])
    if same:
        if suit(starter)==suit(hand[0]):
            flush=5
        elif not crib:
            flush=4
    var nobs=0
    for c in hand:
        if rank(c)==11 and suit(c)==suit(starter):
            nobs=1
    return {"fifteen":fifteen,"pairs":pairs,"runs":runs,"flush":flush,"nobs":nobs,"total":fifteen+pairs+runs+flush+nobs}
static func cpu_discards(hand: Array) -> Array:
    var best: Array=[]
    var best_score=-1
    for i in range(hand.size()):
        for j in range(i+1,hand.size()):
            var kept=hand.duplicate()
            kept.remove_at(j)
            kept.remove_at(i)
            var pts=0
            for c in range(52):
                if not c in hand:
                    pts+=hand_points(kept,c)["total"]
            if pts>best_score:
                best_score=pts
                best=[hand[i],hand[j]]
    return best
static func cpu_play(hand: Array,seq: Array,total: int) -> int:
    var best=-1
    var score=-1
    for c in legal(hand,total):
        var p=peg_points(seq,c,total)
        if p>score:
            best=c
            score=p
    return best
