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
            var typed: Array = R.blank(p)
            check(R.hint_at(p,typed,i)==0,"hint on blank starts at the first letter")
            check(R.hint_at(p,typed,i,2)==2,"hint writes at the chosen empty place")
            typed[i]=R.put(typed[i],0,answer.substr(0,1))
            check(R.hint_at(p,typed,i,0)==1,"hint skips a chosen place that is already right")
            typed[i]=answer
            check(R.hint_at(p,typed,i)==-1,"a finished answer needs no hint")
        var old: Array=[]
        for item in p["items"]:
            old.append(item["answer"].substr(0,2))
        check(R.valid(p,old),"a save of 1.0 stays readable")
        var pad: Array=R.padded(p,old)
        check(pad[0].length()==p["items"][0]["answer"].length() and R.filled(pad[0])==2,"saved prefixes keep their letters")
    check(R.MINIS.size()==12,"the twelve warm-ups keep their numbers")
    check(R.PUZZLES.size()>=R.MINIS.size()+90,"at least ninety full acrostics")
    var passages: Dictionary={}
    for k in range(R.MINIS.size(),R.PUZZLES.size()):
        var p: Dictionary=R.PUZZLES[k]
        var firsts:=""
        var seen: Dictionary={}
        var letters:=0
        for item in p["items"]:
            firsts+=item["answer"].substr(0,1)
            check(not seen.has(item["answer"]),"no answer twice in one puzzle")
            seen[item["answer"]]=true
            check(item["answer"].length()>=4 and item["answer"].length()<=9,"answers are 4 to 9 letters")
            check(not item["clue"].to_upper().contains(item["answer"]),"clue does not give the answer")
            letters+=item["answer"].length()
        check(firsts==p["title"].replace(" ",""),"first letters spell the title: "+p["title"])
        var in_phrase:=0
        for c in p["phrase"]:
            if c in R.LETTERS:
                in_phrase+=1
        check(letters==in_phrase,"every letter of the passage is used once: "+p["title"])
        check(not passages.has(p["phrase"]),"no passage twice")
        passages[p["phrase"]]=true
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
