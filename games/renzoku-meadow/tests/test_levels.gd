extends SceneTree
## Level catalogue: enough levels, each loads, each reference solution is accepted
## by the game's own rules, each has exactly one solution, and no two are the same.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    expect(Factory.COUNT>=50,"catalogue has at least 50 levels (found %d)"%Factory.COUNT)
    expect(Factory.FIXTURES.size()==Factory.COUNT,"COUNT matches the number of fixtures")
    var names:Dictionary={}
    var signatures:Dictionary={}
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        expect(puzzle["size"]==4 and puzzle["name"] is String and String(puzzle["name"])!="",
            "level %d loads with a name and 4x4 size"%(index+1))
        expect(Rules.valid_level(puzzle),"level %d passes structural validation"%(index+1))
        expect(Rules.count_solutions(puzzle,2)==1,"level %d has exactly one solution"%(index+1))
        var answer:Array=Factory.reference_solution(index)
        expect(Rules.valid_entries(puzzle,answer),"level %d reference solution is a valid entry set"%(index+1))
        expect(Rules.complete(puzzle,answer),"level %d reference solution is accepted as solved"%(index+1))
        expect(not Rules.complete(puzzle,Rules.blank(puzzle)),"level %d starts unsolved"%(index+1))
        var name:String=String(puzzle["name"])
        expect(not names.has(name),"level %d name %s is unique"%[index+1,name])
        names[name]=true
        var signature:String=str(puzzle["dots"])+"|"+str(puzzle["givens"])
        expect(not signatures.has(signature),"level %d data is not identical to an earlier level"%(index+1))
        signatures[signature]=true
    print("Levels: checks=%d failures=%d"%[checks,failures])
    quit(0 if failures==0 else 1)
