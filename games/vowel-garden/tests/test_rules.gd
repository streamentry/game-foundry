extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,what:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+what)

## Reading-order word index (non-empty tokens) of the blank at `slot`.
func _word_of_slot(pattern:String,slot:int)->int:
    var word:int=-1
    var seen:int=0
    var in_word:bool=false
    for ch in pattern:
        if ch==" ":
            in_word=false
            continue
        if not in_word:
            word+=1
            in_word=true
        if ch=="_":
            if seen==slot:return word
            seen+=1
    return -1

func _initialize()->void:
    var seen:Dictionary={}
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        expect(Rules.valid_level(puzzle),"board %d source structure valid"%index)
        var n:int=Rules.count_solutions(puzzle,2)
        expect(n>=1 and n<=2,"board %d has one or two accepted fills (cap 2)"%index)
        var answer:Array=Factory.reference_solution(index)
        expect(Rules.valid_entries(puzzle,answer),"board %d authored answer is a valid state"%index)
        expect(Rules.complete(puzzle,answer),"board %d authored answer passes visible rules"%index)
        expect(not Rules.complete(puzzle,Rules.blank(puzzle)),"board %d starts unsolved"%index)
        var signature:String=str(puzzle)
        expect(not seen.has(signature),"board %d has different original clues"%index)
        seen[signature]=true
    var first_puzzle:Dictionary=Factory.make(0)
    expect(not Rules.valid_entries(first_puzzle,[0,1]),"truncated saved board rejected")
    var malformed:Array=Rules.blank(first_puzzle)
    malformed[malformed.size()-1]=999
    expect(not Rules.valid_entries(first_puzzle,malformed),"out of range saved entry rejected")

    var board:Dictionary=Factory.make(0)
    expect(Rules.reveal(board,Rules.blank(board))==board["pattern"],
        "authored consonant pattern shown with vowel blanks")
    var answer:Array=Factory.reference_solution(0)
    expect(not Rules.reveal(board,answer).contains("_"),
        "accepted phrase has no missing vowel")
    var wrong:Array=answer.duplicate()
    wrong[0]=(int(wrong[0])%5)+1
    expect(not Rules.complete(board,wrong),"a different vowel is not the accepted phrase")

    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        var authored:Array=Factory.reference_solution(index)
        expect(Rules.unaccepted_words(puzzle,authored).is_empty(),
            "board %d authored answer has no unaccepted word"%index)
        expect(Rules.unaccepted_words(puzzle,Rules.blank(puzzle)).is_empty(),
            "board %d blank state judges no word"%index)
        var found:bool=false
        for slot in range(authored.size()):
            for value in range(1,6):
                if value==int(authored[slot]):continue
                var changed:Array=authored.duplicate()
                changed[slot]=value
                if Rules.complete(puzzle,changed):continue
                var word:int=_word_of_slot(str(puzzle["pattern"]),slot)
                var bad:Array=Rules.unaccepted_words(puzzle,changed)
                expect(bad.has(word),"board %d slot %d change flags its word"%[index,slot])
                found=true
                break
            if found:break
        expect(found,"board %d has a single vowel change that is not accepted"%index)
        var partial:Array=authored.duplicate()
        partial[0]=0
        expect(Rules.unaccepted_words(puzzle,partial).is_empty(),
            "board %d part-filled phrase judges no word"%index)
    var sample:Dictionary=Factory.make(0)
    expect(Rules.unaccepted_words(sample,[1,1]).is_empty(),"invalid entries judge no word")

    print("Rules: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
