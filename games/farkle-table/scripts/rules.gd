extends RefCounted
const TARGET = 10000
static func score(dice: Array) -> int:
    if dice.is_empty() or dice.size()>6:
        return 0
    var counts = [0,0,0,0,0,0,0]
    for d in dice:
        if not d is int or d<1 or d>6:
            return 0
        counts[d]+=1
    if dice.size()==6:
        var pairs = 0
        var straight = true
        for i in range(1,7):
            straight = straight and counts[i]==1
            if counts[i]==2:
                pairs+=1
        if straight or pairs==3:
            return 1500
    var result = 0
    for i in range(1,7):
        var n = counts[i]
        if n>=3:
            result+=(1000 if i==1 else i*100)*(n-2)
        elif n>0:
            if i!=1 and i!=5:
                return 0
            result+=n*(100 if i==1 else 50)
    return result
static func subset(dice: Array, mask: int) -> Array:
    var result: Array = []
    for i in range(dice.size()):
        if mask & (1<<i):
            result.append(dice[i])
    return result
static func best(dice: Array) -> Dictionary:
    var result = {"mask":0,"score":0}
    for mask in range(1,1<<dice.size()):
        var pts = score(subset(dice,mask))
        if pts>result["score"]:
            result = {"mask":mask,"score":pts}
    return result
static func remaining(total: int, kept: int) -> int:
    return 6 if total==kept else total-kept
static func valid_save(s: Dictionary) -> bool:
    var a = s.get("scores")
    if not a is Array or a.size()!=2 or not s.get("cpu") is bool:
        return false
    for v in a:
        if not (v is int or v is float) or v!=int(v) or v<0 or v>100000:
            return false
    return s.get("turn") in [0,1]
