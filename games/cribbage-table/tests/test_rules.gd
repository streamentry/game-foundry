extends SceneTree
const R = preload("res://scripts/rules.gd")
const A = preload("res://scripts/advice.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    check(R.deck().size()==52,"deck")
    check(R.value(12)==10 and R.rank(13)==1,"ranks")
    check(R.peg_points([],4,10)==2,"fifteen")
    check(R.peg_points([4],17,5)==2,"pair")
    check(R.peg_points([1,3],2,6)==3,"unordered run")
    check(R.peg_points([],12,25)==-1,"illegal peg")
    check(R.hand_points([4,17,30,49],43)["total"]==29,"29-point hand")
    check(R.hand_points([0,1,2,3],17)["flush"]==4,"hand flush")
    check(R.hand_points([0,1,2,3],17,true)["flush"]==0,"crib flush")
    check(R.legal([0,12],30)==[0],"legal count")
    check(R.cpu_discards([0,1,2,3,4,5]).size()==2,"discard heuristic")
    check(A.peg_advice([12],[],25)["card"]==-1,"advice: no legal card")
    var fifteen_advice: Dictionary = A.peg_advice([4,1],[9],10)
    check(fifteen_advice["card"]==4 and "fifteen" in fifteen_advice["reason"],"advice: prefers scoring card")
    check(A.peg_advice([4,1],[22],16)["card"]==1,"advice: avoids 21")
    check(A.card_words(4)=="5 of clubs","card words 5")
    check(A.card_words(10)=="Jack of clubs","card words jack")
    check(A.card_words(39)=="Ace of spades","card words ace")
    var rng := RandomNumberGenerator.new()
    rng.seed = 42
    var bad := 0
    for trial in range(2000):
        var pool: Array = R.deck()
        var hand: Array = []
        for k in range(rng.randi_range(1,4)):
            var hi := rng.randi_range(0,pool.size()-1)
            hand.append(pool[hi])
            pool.remove_at(hi)
        var seq: Array = []
        for k in range(rng.randi_range(0,3)):
            var si := rng.randi_range(0,pool.size()-1)
            seq.append(pool[si])
            pool.remove_at(si)
        var total := 0
        for c in seq:
            total += R.value(c)
        if total > 31:
            continue
        var hand_before: Array = hand.duplicate()
        var seq_before: Array = seq.duplicate()
        var advice: Dictionary = A.peg_advice(hand,seq,total)
        var card: int = advice["card"]
        var legal: Array = R.legal(hand,total)
        var ok := (card == -1) == legal.is_empty()
        if not legal.is_empty():
            ok = ok and legal.has(card)
            var best := -1
            for c in legal:
                best = maxi(best, R.peg_points(seq,c,total))
            if best > 0:
                ok = ok and R.peg_points(seq,card,total) == best
        ok = ok and hand == hand_before and seq == seq_before
        ok = ok and A.peg_advice(hand,seq,total) == advice
        if not ok:
            bad += 1
    check(bad == 0,"advice fuzz: %d bad trials" % bad)
    # Show lines always add up to the rules total (G5), 3,000 seeded hands.
    var CL = load("res://scripts/count_lines.gd")
    var rng2 = RandomNumberGenerator.new()
    rng2.seed = 2026
    var mismatched = 0
    for trial in range(3000):
        var d = R.deck()
        for i in range(d.size()-1,0,-1):
            var j = rng2.randi_range(0,i)
            var tmp = d[i]
            d[i] = d[j]
            d[j] = tmp
        var h = d.slice(0,4)
        var crib_flag = trial % 3 == 0
        var sum = 0
        for ln in CL.lines(h,d[4],crib_flag):
            sum += int(ln["pts"])
        if sum != int(R.hand_points(h,d[4],crib_flag)["total"]):
            mismatched += 1
    check(mismatched == 0,"count lines differ from rules on %d hands" % mismatched)
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
