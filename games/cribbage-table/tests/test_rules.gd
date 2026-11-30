extends SceneTree
const R = preload("res://scripts/rules.gd")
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
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
