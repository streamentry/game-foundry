extends SceneTree
## Deduction trace: every catalogue board must be solved by reasoning alone
## (row/column elimination, edge arc consistency, hidden and naked singles), with
## no guessing, and the deduced grid must equal the reference solution.
const Factory=preload("res://scripts/level_factory.gd")
const Deduce=preload("res://scripts/deduce.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var solved_boards:int=0
    var min_steps:int=-1
    var max_steps:int=0
    var rules_total:Dictionary={"row_col":0,"edge":0,"hidden_single":0,"naked_single":0,"naked_pair":0}
    var unsolved:Array=[]
    for index in range(Factory.COUNT):
        var result:Dictionary=Deduce.solve(Factory.make(index))
        var solved:bool=bool(result["solved"])
        expect(solved,"board %d is solved by deduction alone"%(index+1))
        if not solved:
            unsolved.append(index+1)
            continue
        var grid:Array=result["grid"]
        var reference:Array=Factory.reference_solution(index)
        var matches:bool=grid.size()==16
        for cell in range(16):
            if not matches:break
            if int(grid[cell])!=int(reference[cell]):matches=false
        expect(matches,"board %d deduced grid equals the reference solution"%(index+1))
        solved_boards+=1
        var steps:int=int(result["steps"])
        min_steps=steps if min_steps<0 else mini(min_steps,steps)
        max_steps=maxi(max_steps,steps)
        var used:Dictionary=result["rules_used"]
        for name in used:
            rules_total[name]=int(rules_total.get(name,0))+int(used[name])
    if not unsolved.is_empty():
        print("Deduce unsolved boards (1-based): %s"%str(unsolved))
    print("Deduce: %d/%d boards solved by deduction, steps min %d max %d, rules used: %s"
        %[solved_boards,Factory.COUNT,maxi(min_steps,0),max_steps,str(rules_total)])

    var blank:Dictionary=Factory.make(0)
    blank["givens"]=[]
    var no_clues:Dictionary=Deduce.solve(blank)
    expect(not bool(no_clues["solved"]),"a board with no givens is not reported solved by deduction")
    expect((no_clues["grid"] as Array).size()==16,"a board with no givens still returns a 16-cell grid")

    print("Deduce checks=%d failures=%d"%[checks,failures])
    quit(0 if failures==0 else 1)
