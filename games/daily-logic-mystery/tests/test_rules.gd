extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    check(R.FILES.size()==12,"expanded case count")
    for p in R.catalog():
        check(R.count(p)==1,"unique case")
        check(R.complete(p,p["answer"]),"solution satisfies clues")
        check(not R.complete(p,R.blank(p["people"].size())),"blank not solved")
    var a=R.assign(R.blank(),0,0,2)
    a=R.assign(a,0,1,2)
    check(a[0]==[-1,2,-1],"unique choice")
    check(not R.valid([[0,0,1],[-1,-1,-1]]),"reject duplicates")
    for p in R.FILES:
        var b=R.blank(4)
        check(R.valid(b,4),"four-person state")
        check(R.matching(p,b).size()==1,"exhaustive unique solution")
        var hint=R.deduction(p,b)
        check(hint["kind"] in ["direct","deduced"],"valid hint")
        check(p["answer"][hint["group"]][hint["person"]]==hint["value"],"hint agrees with exact solver")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
