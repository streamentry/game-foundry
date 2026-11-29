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
    expect(Factory.COUNT>=50,"level count is at least 50 (found %d)"%Factory.COUNT)
    expect(Factory.COUNT==180,"level count is exactly 180 (found %d)"%Factory.COUNT)
    var names:Dictionary={}
    var boards:Dictionary={}
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        expect(Rules.valid_level(puzzle),"level %d make() is a valid board"%index)
        var answer:Array=Factory.reference_solution(index)
        expect(Rules.complete(puzzle,answer),"level %d reference solution is accepted as solved"%index)
        var walk:Array=Rules.blank(puzzle)
        var replay_ok:bool=true
        for step in Factory.reference_moves(index):
            walk=Rules.moved(walk,int(step))
            if walk.is_empty():
                replay_ok=false
                break
        expect(replay_ok and Rules.complete(puzzle,walk),"level %d reference moves replay to solved"%index)
        var name:String=str(puzzle["name"]).to_lower()
        expect(not names.has(name),"level %d name is unique"%index)
        names[name]=true
        var board_key:String=str(puzzle["initial"])
        expect(not boards.has(board_key),"level %d has different starting data"%index)
        boards[board_key]=true
    print("Levels: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
