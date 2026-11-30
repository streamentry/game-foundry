extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    for p in R.LEVELS:
        check(R.count(p)==1,"unique crossing solution")
        var a: Array = []
        for w in p["answer"]:
            a.append(p["words"].find(w))
        check(R.complete(p,a),"valid answer")
        check(not R.complete(p,R.blank()),"blank not solved")
        check(R.board(p,[0,0,-1,-1]).is_empty(),"reject duplicate")
        check(R.board(p,[99,-1,-1,-1]).is_empty(),"reject corrupt save")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
