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
    expect(Factory.COUNT>=50,"at least 50 levels (found %d)"%Factory.COUNT)
    var names:Dictionary={}
    var signatures:Dictionary={}
    for index in range(Factory.COUNT):
        var board:Dictionary=Factory.make(index)
        expect(Rules.valid_level(board),"level %d passes rules structure check"%(index+1))
        var answer:Array=Factory.reference_solution(index)
        expect(Rules.valid_entries(board,answer),"level %d reference is a legal sequence"%(index+1))
        expect(Rules.complete(board,answer),"level %d reference is accepted as solved"%(index+1))
        expect(not Rules.complete(board,Rules.blank(board)),"level %d starts unsolved"%(index+1))
        var name:String=str(board["name"])
        expect(not names.has(name),"level %d name is unique"%(index+1))
        names[name]=true
        var signature:String=str([board["start"],board["goal"],board["words"]])
        expect(not signatures.has(signature),"level %d data is unique"%(index+1))
        signatures[signature]=true
    print("Levels: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
