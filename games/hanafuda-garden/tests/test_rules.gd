extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    check(R.deck().size()==48,"deck")
    check(R.matches(0,[1,4,3])==[1,3],"month match")
    check(not R.valid_deal([0,1,2,3]),"redeal four")
    var table=[1,2]
    var won: Array=[]
    check(not R.capture(0,table,won),"choice required")
    check(R.capture(0,table,won,1) and table==[2] and won==[0,1],"capture selected pair")
    check(R.yaku([0,8,28])["points"]==5,"three brights")
    check(R.yaku([0,8,28,40,44])["points"]==10,"five brights")
    check(R.yaku([20,24,36])["points"]==5,"animal set")
    check(R.yaku([1,5,9])["points"]==5,"red ribbons")
    check(R.yaku([21,33,37])["points"]==5,"blue ribbons")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
