extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    check(R.EDITIONS.size()==46,"expanded pack size")
    check(R.DAILY.size()==320,"daily pack size")
    var keys := {}
    for p in R.catalog():
        var k := ",".join(PackedStringArray(p["words"]))
        check(not keys.has(k),"no duplicate word banks across the catalog")
        keys[k]=true
    for p in R.catalog():
        check(R.count(p)==1,"unique crossing solution")
        var a: Array = []
        for w in p["answer"]:
            a.append(p["words"].find(w))
        check(R.complete(p,a),"valid answer")
        check(not R.complete(p,R.blank(p)),"blank not solved")
        var dup=R.blank(p)
        dup[0]=0
        dup[1]=0
        check(R.board(p,dup).is_empty(),"reject duplicate")
        var invalid=R.blank(p)
        invalid[0]=99
        check(R.board(p,invalid).is_empty(),"reject corrupt save")
        check(R.hint(p,R.blank(p))["kind"] in ["forced","inspect"],"hint uses constraints")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
