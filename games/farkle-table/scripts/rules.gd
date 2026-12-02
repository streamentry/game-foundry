extends RefCounted
const TARGET = 10000
# Exact number of non-scoring outcomes among 6^n ordered fair rolls.
const BUST_COUNTS = [0,4,16,60,204,600,1080]
const TARGETS = [3000,10000]
static func bust_probability(n: int) -> float:
    if n<1 or n>6:
        return 0.0
    return float(BUST_COUNTS[n])/pow(6,n)
## Farkle message with the exact no-score odds. lost_text is the formatted lost amount.
static func farkle_text(n: int, lost: int, lost_text: String) -> String:
    var word := "die" if n == 1 else "dice"
    var odds := 100.0 * bust_probability(n)
    if lost > 0:
        return "Farkle — %d %s had a %.1f%% chance of no score. This turn's %s is lost." % [n, word, odds, lost_text]
    return "Farkle — %d %s had a %.1f%% chance of no score. Nothing was lost this time." % [n, word, odds]
static func has_score(dice: Array) -> bool:
    var counts=[0,0,0,0,0,0,0]
    for d in dice:
        if not d is int or d<1 or d>6:
            return false
        counts[d]+=1
    if counts[1]>0 or counts[5]>0:
        return true
    for n in counts:
        if n>=3:
            return true
    return dice.size()==6 and counts.count(2)==3
static func explain(dice: Array) -> String:
    if dice.is_empty():
        return "Select one or more scoring dice."
    if score(dice)==0:
        return "Every selected die must belong to a scoring combination."
    var counts=[0,0,0,0,0,0,0]
    for d in dice:
        counts[d]+=1
    if dice.size()==6 and counts.count(1)==6:
        return "Straight · 1,500"
    if dice.size()==6 and counts.count(2)==3:
        return "Three pairs · 1,500"
    var parts: Array[String]=[]
    for d in range(1,7):
        var n=counts[d]
        if n>=3:
            var p=(1000 if d==1 else d*100)*(n-2)
            parts.append("%d × %d = %d" % [n,d,p])
        elif n>0:
            parts.append("%d × %d = %d" % [n,d,n*(100 if d==1 else 50)])
    return " + ".join(parts)
static func bank_threshold(personality: int,n: int,remaining_to_win: int) -> int:
    var base=[350,550,800][clampi(personality,0,2)]
    if n<=2:
        base=int(base*0.55)
    elif n>=5:
        base=int(base*1.5)
    return maxi(1,mini(base,remaining_to_win))
static func valid_round(s: Dictionary) -> bool:
    if not valid_save(s):
        return false
    for key in ["left","mask","points"]:
        var v=s.get(key)
        if not (v is int or v is float) or v!=int(v):
            return false
    var n=int(s["left"])
    var mask=int(s["mask"])
    var pts=int(s["points"])
    var d=s.get("dice")
    if n<1 or n>6 or pts<0 or pts>100000 or not d is Array or (not d.is_empty() and d.size()!=n):
        return false
    if mask<0 or mask>=(1<<d.size()):
        return false
    for v in d:
        if not (v is int or v is float) or v!=int(v) or v<1 or v>6:
            return false
    return true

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
## Optional advice for "Ask the table". Never selects or plays; deterministic.
static func advise(dice: Array, points: int, remaining_to_win: int) -> Dictionary:
    var b := best(dice)
    if b["score"] == 0:
        return {"mask":0,"score":0,"action":"none","text":"No scoring dice in this roll."}
    var kept := subset(dice, b["mask"])
    var n := remaining(dice.size(), kept.size())
    var total := points + int(b["score"])
    var threshold := bank_threshold(1, n, remaining_to_win)
    var action := "bank" if total >= remaining_to_win or total >= threshold else "roll"
    var faces := PackedStringArray()
    for d in kept:
        faces.append(str(d))
    var risk := 100.0 * bust_probability(n)
    var text := "Most points: set aside %s for %d. " % [", ".join(faces), int(b["score"])]
    if action == "bank":
        text += "Banking %d is the steady choice; %d dice left have a %.1f%% no-score risk." % [total, n, risk]
    else:
        text += "A steady player would roll %d more (%.1f%% no-score risk)." % [n, risk]
    return {"mask": b["mask"], "score": b["score"], "action": action, "text": text}
static func valid_save(s: Dictionary) -> bool:
    var a = s.get("scores")
    if not a is Array or a.size()!=2 or not s.get("cpu") is bool:
        return false
    for v in a:
        if not (v is int or v is float) or v!=int(v) or v<0 or v>100000:
            return false
    return s.get("turn") in [0,1]
## Gentle note for the total solo wins at the table. Only a few counts get one.
static func milestone(total_wins: int) -> String:
    match total_wins:
        1:
            return "First win at the table."
        5:
            return "Fifth win at the table."
        10:
            return "Tenth win at the table."
        25:
            return "Twenty-five wins at the table."
        50:
            return "Fifty wins at the table."
    return ""
