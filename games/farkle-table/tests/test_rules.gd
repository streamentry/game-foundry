extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    check(R.score([1,5])==150,"singles")
    check(R.score([1,1,1])==1000,"triple ones")
    check(R.score([2,2,2,2])==400,"four")
    check(R.score([6,6,6,5])==650,"triple and single")
    check(R.score([1,2])==0,"all dice must score")
    check(R.score([1,2,3,4,5,6])==1500,"straight")
    check(R.score([2,2,3,3,4,4])==1500,"pairs")
    check(R.best([2,3,4,6])["score"]==0,"bust")
    check(R.best([1,2,3,5])["score"]==150,"best")
    check(R.remaining(3,3)==6,"hot dice")
    check(not R.valid_save({"scores":[-1,0],"turn":0,"cpu":true}),"invalid save")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
