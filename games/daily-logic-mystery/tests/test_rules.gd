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
    var sizes := {"1": 0, "2": 0, "3": 0, ">3": 0}
    for p in R.catalog():
        var n: int = p["people"].size()
        var blank_board = R.blank(n)
        var h: Dictionary = R.deduction(p, blank_board)
        if h["kind"] != "deduced":
            continue
        var g: int = h["group"]
        var i: int = h["person"]
        var v: int = h["value"]
        var why: Array = R.supporting_clues(p, blank_board, g, i, v)
        check(not why.is_empty(), "deduced hint has supporting clues")
        var key := str(why.size()) if why.size() <= 3 else ">3"
        sizes[key] = sizes.get(key, 0) + 1
        for k in why:
            var released := false
            for s in R.matching(p, blank_board, k):
                if s[g][i] != v:
                    released = true
            check(released, "supporting clue releases the forced value")
        for k in range(p["clues"].size()):
            if k in why:
                continue
            for s in R.matching(p, blank_board, k):
                check(s[g][i] == v, "non-supporting clue keeps the value forced")
    print("supporting clue sizes: ", sizes)
    # Clue text audit: each sentence names what its data refers to and says "not" exactly when negative.
    for p in R.catalog():
        check(p["text"].size()==p["clues"].size(),"one sentence per clue in "+p["title"])
        for k in range(p["clues"].size()):
            var c=p["clues"][k]
            var t: String=p["text"][k]
            var names: Array=[]
            if c[0]<2:
                names=[p["people"][c[2]],(p["x"] if c[1]==0 else p["y"])[c[3]]]
            else:
                names=[p["x"][c[2]],p["y"][c[3]]]
            for w in names:
                check(t.contains(w),"clue text names %s: %s" % [w,t])
            check(t.contains(" not ")==(c[0]%2==1),"negation matches data: "+t)
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
