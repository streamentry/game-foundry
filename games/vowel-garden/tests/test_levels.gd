extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
## The six authored boards keep their original fill cap exemption (matched by name,
## since the breather order moved them).
const AUTHORED:Array=["Gentle Weather","Simple Joys","At Home","On the Road","In the Garden","A Short Note"]
## Gentle Weather is board 49 in the breather order (it was board 1 before the reorder).
const GENTLE_WEATHER:int=48
var checks:int=0
var failures:int=0

func expect(ok:bool,what:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+what)

func _initialize()->void:
    expect(Factory.COUNT>=50,"at least 50 levels (found %d)"%Factory.COUNT)
    expect(Factory.COUNT==120,"exactly 120 levels (found %d)"%Factory.COUNT)
    expect(Factory.FIXTURES.size()==Factory.COUNT,"FIXTURES size matches COUNT")
    var names:Dictionary={}
    var signatures:Dictionary={}
    var fill_counts:Array=[]
    var alternatives:int=0
    var invalid_rejected:int=0
    for index in range(Factory.COUNT):
        var label:String="level %d"%(index+1)
        var board:Dictionary=Factory.make(index)
        expect(Rules.valid_level(board),label+" has a valid pattern")
        var answer:Array=Factory.reference_solution(index)
        expect(Rules.valid_entries(board,answer),label+" authored answer is a valid state")
        expect(Rules.complete(board,answer),label+" authored answer is accepted")
        expect(not Rules.complete(board,Rules.blank(board)),label+" starts unsolved")
        expect(not Rules.reveal(board,answer).contains("_"),label+" reveals with no blanks")

        # Invalid fill: change the first vowel until the word is not in the accept list.
        var invalid:Array=[]
        for v in range(1,6):
            var candidate:Array=answer.duplicate()
            candidate[0]=v
            if v!=int(answer[0]) and not Rules.complete(board,candidate):
                invalid=candidate
                break
        expect(not invalid.is_empty(),label+" has an invalid fill to reject")
        if not invalid.is_empty():
            invalid_rejected+=1
            expect(not Rules.complete(board,invalid),label+" invalid fill is rejected")

        # Known valid alternative: any level with more than one fill gets one checked.
        var fills:int=Rules.fill_count(board)
        fill_counts.append(fills)
        if fills>=2:
            var alt:Array=Rules.alternative_fill(board,answer)
            expect(not alt.is_empty(),label+" reports an alternative for %d fills"%fills)
            expect(Rules.complete(board,alt),label+" alternative fill is accepted")
            alternatives+=1
        if not AUTHORED.has(str(board["name"])):
            expect(fills<=2,label+" has at most 2 valid fills (found %d)"%fills)

        var name:String=str(board["name"])
        expect(not names.has(name),label+" name is unique ("+name+")")
        names[name]=true
        var signature:String=str(board["pattern"])+"|"+str(answer)
        expect(not signatures.has(signature),label+" is not a duplicate")
        signatures[signature]=true
        for word in str(board["pattern"]).split(" "):
            expect(word.length()<=8,label+" word fits one row ("+word+")")

    # Gentle Weather ("_" is A or I): the alternative "I" must be accepted explicitly.
    expect(str(Factory.make(GENTLE_WEATHER)["name"])=="Gentle Weather","GENTLE_WEATHER index names Gentle Weather")
    var first:Dictionary=Factory.make(GENTLE_WEATHER)
    var with_i:Array=Factory.reference_solution(GENTLE_WEATHER).duplicate()
    with_i[0]=3
    expect(Rules.complete(first,with_i),"Gentle Weather accepts I in place of A (both are everyday words)")

    # A fill with a non-word in it must be rejected at the word level.
    var quiet:Dictionary=Factory.make(GENTLE_WEATHER)
    var broken:Array=Factory.reference_solution(GENTLE_WEATHER).duplicate()
    broken[1]=1
    expect(not Rules.complete(quiet,broken),"QAIET-style non-word fill is rejected")

    var max_fills:int=0
    var listing:PackedStringArray=PackedStringArray()
    for i in range(fill_counts.size()):
        max_fills=maxi(max_fills,int(fill_counts[i]))
        listing.append("%d:%d"%[i+1,int(fill_counts[i])])
    print("Fills per level: "+" ".join(listing))
    print("Max fills per level: %d (new levels are capped at 2)"%max_fills)
    print("Levels with an alternative checked: %d; invalid fills rejected: %d"%[alternatives,invalid_rejected])
    print("Levels: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
