extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    for p in R.LEVELS:
        check(R.solve_count(p)==1,"unique bank-constrained solution")
        check(R.complete(p,p["answer"]),"answer valid")
        check(not R.complete(p,R.blank(p)),"blank not solved")
        check(R.assign(p,R.blank(p),p["givens"][0],"Z")==R.blank(p),"given immutable")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
