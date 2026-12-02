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
        for i in p["items"].size():
            var answer: String = p["items"][i]["answer"]
            var wrong_second := "Z" if answer.substr(1, 1) != "Z" else "Y"
            var filled: Array = R.blank(p)
            check(R.hint(p,filled,i)==answer.substr(0,1),"hint on blank reveals first letter")
            filled[i]=answer.substr(0,1)+wrong_second+wrong_second
            check(R.hint(p,filled,i)==answer.substr(0,2),"hint drops wrong letters and adds the next correct one")
            filled[i]=answer
            check(R.hint(p,filled,i)==answer,"hint on full answer is unchanged")
            filled[i]=""
            for k in answer.length():
                filled[i]=R.hint(p,filled,i)
            check(filled[i]==answer,"repeated hints spell the answer")
    check(R.nearest_linked([10.0,30.0,50.0],[true,false,true],28.0)==0,"nearest linked slot wins on the left")
    check(R.nearest_linked([10.0,30.0,50.0],[true,false,true],45.0)==2,"nearest linked slot wins on the right")
    check(R.nearest_linked([10.0,30.0,50.0],[true,false,true],30.0)==0,"tie goes to the lower index")
    check(R.nearest_linked([10.0,30.0,50.0],[false,false,false],30.0)==-1,"no linked slot returns -1")
    check(R.shape("A KIND DAY.")=="· ···· ···.","shape keeps spaces and punctuation, hides letters")
    for p in R.PUZZLES:
        var shaped: String = R.shape(p["phrase"])
        check(shaped.length()==p["phrase"].length(),"shape keeps the phrase length")
        var letter_left := false
        for c in shaped:
            if c in R.LETTERS:
                letter_left=true
        check(not letter_left,"shape leaves no letters A-Z")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
