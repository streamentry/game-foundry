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

## Size band and card range for a 0-based level index. Boards are ordered by difficulty
## score with breathers (test_breathers.gd), so card counts interleave inside each band:
## 3x3 boards show 3 or 4 cards, 4x4 boards show 4 to 6 cards.
func _expected(index:int)->Array:
    if index<20:return [3,3,4]
    return [4,4,6]

func _initialize()->void:
    expect(Factory.COUNT==60,"target is 60 levels (found %d)"%Factory.COUNT)
    var names:Dictionary={}
    var signatures:Dictionary={}
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        var spec:Array=_expected(index)
        expect(Rules.valid_level(puzzle),"level %d has valid structure"%index)
        expect(int(puzzle["size"])==spec[0],"level %d is %dx%d"%[index+1,spec[0],spec[0]])
        expect(puzzle["words"].size()>=spec[1] and puzzle["words"].size()<=spec[2],"level %d shows %d to %d cards (found %d)"%[index+1,spec[1],spec[2],puzzle["words"].size()])
        expect(str(puzzle["name"]).length()>0,"level %d has a name"%index)
        expect(not names.has(puzzle["name"]),"level %d name is unique"%index)
        names[puzzle["name"]]=true
        var answer:Array=Factory.reference_solution(index)
        expect(answer.size()==spec[0],"level %d answer uses one card per row"%index)
        expect(Rules.valid_entries(puzzle,answer),"level %d reference is a valid state"%index)
        expect(Rules.complete(puzzle,answer),"level %d reference is accepted as solved"%index)
        expect(not Rules.complete(puzzle,Rules.blank(puzzle)),"level %d starts unsolved"%index)
        expect(Rules.count_solutions(puzzle,2)==1,"level %d has exactly one solution among all placements"%index)
        var word_set:Array=puzzle["words"].duplicate()
        word_set.sort()
        var signature:String="%d:%s"%[spec[0],", ".join(word_set)]
        expect(not signatures.has(signature),"level %d uses a card set no other level uses"%index)
        signatures[signature]=true
    # Reuse cap: no four-letter word on more than 3 levels (decoy cards included).
    var reuse:Dictionary={}
    var second_rows:Dictionary={}
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        if int(puzzle["size"])==4:
            for word in puzzle["words"]:
                reuse[word]=int(reuse.get(word,0))+1
            var answer:Array=Factory.reference_solution(index)
            second_rows[str(puzzle["words"][int(answer[1])-1])]=index
    var most_reused:int=0
    for word in reuse:
        most_reused=maxi(most_reused,int(reuse[word]))
    expect(most_reused<=3,"no four-letter word appears on more than 3 levels (max %d)"%most_reused)
    var second_count:int=Factory.COUNT-20
    expect(second_rows.size()==second_count,"no two 4x4 levels share the same second row (%d distinct of %d)"%[second_rows.size(),second_count])
    print("Levels: checks=%d failures=%d"%[checks,failures])
    quit(0 if failures==0 else 1)
