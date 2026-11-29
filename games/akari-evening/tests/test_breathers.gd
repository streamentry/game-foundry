extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
## Difficulty score (see DESIGN.md, Level plan): open squares + lamps,
## where open squares = size*size - numbered walls.
var checks:int=0
var failures:int=0

func expect(ok:bool,what:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+what)

func score_of(index:int)->int:
    var puzzle:Dictionary=Factory.make(index)
    var n:int=int(puzzle["size"])
    var lamps:Array=Rules.lamps(Factory.reference_solution(index))
    return n*n-(puzzle["walls"] as Array).size()+lamps.size()

## position p is 1-based; a breather is easier than the mean of the 4 boards before it and than the board after it.
func is_breather(scores:Array,p:int)->bool:
    var i:int=p-1
    if i<4 or i+1>=scores.size():
        return false
    var before:int=0
    for k in range(i-4,i):
        before+=int(scores[k])
    return int(scores[i])*4<before and scores[i]<scores[i+1]

func _initialize()->void:
    var scores:Array=[]
    for index in range(Factory.COUNT):
        scores.append(score_of(index))
    print("scores by board 1..%d: %s"%[Factory.COUNT,str(scores)])

    var easier:int=0
    for index in range(Factory.COUNT):
        if scores[index]<scores[0]:
            easier+=1
    expect(easier<=2,"board 1 is among the 3 easiest (score %d, %d boards easier)"%[scores[0],easier])

    var windows:Array=[[8,10],[17,19],[26,28],[35,37],[44,46],[53,55]]
    var found_list:Array=[]
    for window in windows:
        var found:int=-1
        for p in range(window[0],window[1]+1):
            if is_breather(scores,p):
                found=p
                break
        expect(found>0,"a breather exists in boards %d-%d"%[window[0],window[1]])
        if found>0:
            found_list.append("%d (score %d)"%[found,scores[found-1]])
    print("breathers: %s"%", ".join(found_list))

    print("Breathers: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
