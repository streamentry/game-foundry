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

func _initialize()->void:
    expect(Factory.COUNT>=50,"at least 50 levels, got %d"%Factory.COUNT)
    expect(Factory.COUNT==100,"target is 100 levels, got %d"%Factory.COUNT)
    var names:Dictionary={}
    var data:Dictionary={}
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        expect(Rules.valid_level(puzzle),"level %d has valid structure"%(index+1))
        var answer:Array=Factory.reference_solution(index)
        expect(answer.size()==int(puzzle["size"])*int(puzzle["size"]),"level %d reference matches its size"%(index+1))
        expect(Rules.valid_entries(puzzle,answer),"level %d reference is a valid state"%(index+1))
        expect(Rules.complete(puzzle,answer),"level %d reference is accepted as solved"%(index+1))
        expect(not Rules.complete(puzzle,Rules.blank(puzzle)),"level %d starts unsolved"%(index+1))
        var name:String=str(puzzle["name"])
        expect(not names.has(name),"level %d name is unique: %s"%[index+1,name])
        names[name]=true
        var signature:String="%d|%s|%s"%[int(puzzle["size"]),str(puzzle["walls"]),str(Rules.lamps(answer))]
        expect(not data.has(signature),"level %d data is not a duplicate"%(index+1))
        data[signature]=true
    print("Levels: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
