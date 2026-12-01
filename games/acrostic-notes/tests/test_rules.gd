extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    for p in R.PUZZLES:
        check(R.valid_fixture(p),"letter mapping exact and disjoint")
        var a: Array=[]
        for item in p["items"]:
            a.append(item["answer"])
        check(R.complete(p,a),"answer accepted")
        check(R.reveal(p,a)==p["phrase"],"reveals original passage")
        check(not R.complete(p,R.blank(p)),"blank not solved")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
