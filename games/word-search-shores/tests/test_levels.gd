extends SceneTree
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
    expect(Factory.COUNT>=50,"at least 50 levels, got %d"%Factory.COUNT)
    expect(Factory.COUNT==180,"target is 180 levels, got %d"%Factory.COUNT)
    var names:Dictionary={}
    var boards:Dictionary={}
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        expect(int(puzzle["size"])==6 and str(puzzle["letters"]).length()==36,
            "level %d has a 6x6 grid"%(index+1))
        expect(Rules.valid_level(puzzle),"level %d passes rules structure"%(index+1))
        expect(Rules.count_solutions(puzzle,2)==1,"level %d: each word occurs once"%(index+1))
        var answer:Array=Factory.reference_solution(index)
        expect(Rules.complete(puzzle,answer),"level %d reference solution is accepted"%(index+1))
        expect(not Rules.complete(puzzle,Rules.blank(puzzle)),"level %d starts unsolved"%(index+1))
        var paths:Array=Factory.reference_paths(index)
        expect(paths.size()==puzzle["words"].size(),"level %d has one path per word"%(index+1))
        for w in range(paths.size()):
            var path:Array=paths[w]
            var first:int=int(path[0])
            var last:int=int(path[path.size()-1])
            expect(Rules.word_at(puzzle,first,last)==str(puzzle["words"][w]),
                "level %d reference path spells its word"%(index+1))
            expect(Rules.matched_word(puzzle,first,last)==w,
                "level %d reference endpoints identify word %d"%[index+1,w])
        var name:String=str(puzzle["name"])
        expect(not names.has(name),"level %d name is unique"%(index+1))
        names[name]=true
        var data:String=str(puzzle["letters"])+"|"+str(puzzle["words"])
        expect(not boards.has(data),"level %d has different data"%(index+1))
        boards[data]=true
    print("Levels: checks=%d failures=%d"%[checks,failures])
    quit(0 if failures==0 else 1)
