extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const REFLECT:Array=[3,2,1,0,6,5,4,8,7,9]
var checks:int=0
var failures:int=0

func expect(ok:bool,what:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+what)

func _key(clues:Array,mirror:bool)->String:
    var parts:PackedStringArray=[]
    for pair in clues:
        var p:int=int(pair[0])
        if mirror:p=REFLECT[p]
        parts.append("%d:%d"%[p,int(pair[1])])
    parts.sort()
    return ",".join(parts)

func _initialize()->void:
    expect(Factory.COUNT>=50,"at least 50 levels, got %d"%Factory.COUNT)
    var names:Dictionary={}
    var exact:Dictionary={}
    var reflected:Dictionary={}
    for i in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(i)
        var label:String="level %d"%(i+1)
        expect(str(puzzle.get("name",""))!="",label+" has a name")
        expect(Rules.valid_level(puzzle),label+" structure valid")
        var answer:Array=Factory.reference_solution(i)
        expect(answer.size()==4,label+" reference has four bottom stones")
        expect(Rules.valid_entries(puzzle,answer),label+" reference is a valid state")
        expect(Rules.complete(puzzle,answer),label+" reference accepted as solved")
        expect(not Rules.complete(puzzle,Rules.blank(puzzle)),label+" starts unsolved")
        var name:String=str(puzzle.get("name",""))
        expect(not names.has(name),label+" name is unique")
        names[name]=true
        var key:String=_key(puzzle["clues"],false)
        expect(not exact.has(key),label+" clues differ from every earlier level")
        exact[key]=true
        var mirror_key:String=_key(puzzle["clues"],true)
        var canonical:String=key if key<mirror_key else mirror_key
        expect(not reflected.has(canonical),label+" is not a reflection of an earlier level")
        reflected[canonical]=true
    print("Levels: checks=%d failures=%d"%[checks,failures])
    quit(0 if failures==0 else 1)
