extends SceneTree
## Idea schedule (QA L5, G6). Walks boards 1..COUNT in play order and checks that:
##   (a) board 1 has the fewest ideas of all boards,
##   (b) every board adds at most one idea not seen on an earlier board,
##   (c) consecutive boards that add an idea are at most 12 apart (the first within 12
##       of board 1), and the last new idea appears at or after board COUNT - 12,
##   (d) every idea has a plain name in LevelPlan.IDEA_NAMES, and every named idea appears.
## Prints the idea schedule (board -> new idea).
const Factory=preload("res://scripts/level_factory.gd")
const LevelPlan=preload("res://scripts/level_plan.gd")
const GAP_MAX:int=12

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+what)


func _initialize()->void:
    _run()
    print("Level plan: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)


func _run()->void:
    var count:int=Factory.COUNT
    expect(count==180,"there are 180 boards (found %d)"%count)
    var per_board:Array=[]
    var fewest:int=1<<20
    for index in range(count):
        var tags:Array=LevelPlan.ideas_in(Factory.make(index))
        per_board.append(tags)
        fewest=mini(fewest,tags.size())
    expect(per_board[0].size()==fewest,"board 1 has the fewest ideas (%d, fewest %d)"%[per_board[0].size(),fewest])

    var seen:Dictionary={}
    var last_new:int=0
    var schedule:PackedStringArray=PackedStringArray()
    for index in range(count):
        var tags:Array=per_board[index]
        var fresh:Array=[]
        for tag in tags:
            expect(LevelPlan.IDEA_NAMES.has(tag),"board %d idea %s has a name"%[index+1,tag])
            if not seen.has(tag):fresh.append(tag)
        expect(fresh.size()<=1,"board %d adds at most one new idea (found %s)"%[index+1,str(fresh)])
        if fresh.size()==1:
            var gap:int=index+1-last_new
            expect(gap<=GAP_MAX,"board %d is at most %d boards after the last new idea (gap %d)"%[index+1,GAP_MAX,gap])
            schedule.append("%d %s"%[index+1,fresh[0]])
            last_new=index+1
        for tag in tags:
            seen[tag]=true

    expect(last_new>=count-GAP_MAX,"the last new idea is at board %d or later (found %d)"%[count-GAP_MAX,last_new])
    expect(seen.size()==LevelPlan.IDEA_NAMES.size(),"every named idea appears on a board (%d of %d)"%[seen.size(),LevelPlan.IDEA_NAMES.size()])
    print("Idea schedule (board: new idea): %s"%", ".join(schedule))
    print("Idea schedule: %d ideas, last new idea at board %d"%[schedule.size(),last_new])
