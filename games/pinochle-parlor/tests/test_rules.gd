extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    check(R.deck().size()==48,"deck")
    check(R.rank(10)==5 and R.suit(12)==1,"rank/suit")
    check(R.beats(10,8,1),"ace beats ten")
    check(R.beats(12,10,1),"trump wins")
    check(not R.beats(24,10,1),"off suit loses")
    check(R.legal([0,10,12],8,1,true)==[10],"beat in suit")
    check(R.legal([0,12],8,1,true)==[0],"follow before trump")
    check(R.legal([24,12],8,1,true)==[12],"must trump")
    check(R.legal([24,12],8,1,false)==[24,12],"stock open")
    check(R.meld([4,6],0)["points"]==40,"royal marriage")
    check(R.meld([2,4,6,8,10],0)["points"]==150,"run")
    check(R.meld([14,40],0)["points"]==40,"pinochle jack of diamonds and queen of spades")
    check(R.meld([26,40],0)["points"]==0,"jack of hearts is not pinochle")
    check(R.meld([14,15,40,41],0)["points"]==80,"double pinochle")
    var points=0
    for c in R.deck():
        points+=R.VALUES[R.rank(c)]
    check(points+10==250,"total trick points")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
