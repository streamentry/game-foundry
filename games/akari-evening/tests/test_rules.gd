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
    var seen:Dictionary={}
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        expect(Rules.valid_level(puzzle),"board %d source structure valid"%index)
        var n:int=Rules.count_solutions(puzzle,2)
        expect(n==1,"board %d has exactly one mathematical solution, accepted sequence or verified solvability"%index)
        var answer:Array=Factory.reference_solution(index)
        expect(Rules.valid_entries(puzzle,answer),"board %d authored answer is a valid state"%index)
        expect(Rules.complete(puzzle,answer),"board %d authored answer passes visible rules"%index)
        expect(not Rules.complete(puzzle,Rules.blank(puzzle)),"board %d starts unsolved"%index)
        var signature:String=str(puzzle)
        expect(not seen.has(signature),"board %d has different original clues"%index)
        seen[signature]=true
    var first_puzzle:Dictionary=Factory.make(0)
    expect(not Rules.valid_entries(first_puzzle,[0,1]),"truncated saved board rejected")
    var malformed:Array=Rules.blank(first_puzzle)
    malformed[malformed.size()-1]=999
    expect(not Rules.valid_entries(first_puzzle,malformed),"out of range saved entry rejected")

    var board:Dictionary=Factory.make(0)
    var ref:Array=Factory.reference_solution(0)
    expect(Rules.no_collision(board,ref),"reference lamps do not shine at each other")
    var light:int=0
    for p in range(16):
        if int(ref[p])==1:light+=1
    expect(light>=2,"original board requires multiple lamps")
    var walls:Dictionary=Rules.wall_map(board)
    for p in walls:
        expect(int(ref[p])==3,"numbered walls remain blocked in saved state")

    var lit_blank:Array=Rules.lit_count(board,Rules.blank(board))
    expect(lit_blank[0]==0 and lit_blank[1]==int(board["size"])**2-board["walls"].size(),"blank board lights no squares")
    var lit_solved:Array=Rules.lit_count(board,ref)
    expect(lit_solved[0]==lit_solved[1] and lit_solved[1]>0,"authored solution lights every open square")

    var hinted_levels:int=0
    var hint_total:int=0
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        var answer:Array=Factory.reference_solution(index)
        var entries:Array=Rules.blank(puzzle)
        var walls_here:Dictionary=Rules.wall_map(puzzle)
        var steps:int=0
        while steps<200:
            var h:Dictionary=Rules.hint(puzzle,entries)
            if h.is_empty():break
            var cell:int=int(h["cell"])
            expect(not walls_here.has(cell),"hint never targets a wall on board %d"%(index+1))
            if str(h["kind"])=="lamp":
                expect(int(answer[cell])==1,"lamp hint on board %d matches the unique solution"%(index+1))
                entries[cell]=1
            else:
                expect(int(answer[cell])!=1,"dark hint on board %d matches the unique solution"%(index+1))
                entries[cell]=2
            expect(Rules.valid_entries(puzzle,entries) and Rules.no_collision(puzzle,entries),
                "hinted board %d stays legal"%(index+1))
            steps+=1
        if steps>0:hinted_levels+=1
        hint_total+=steps
    expect(hinted_levels>0,"hints produce at least one deduction across the set")
    expect(Rules.hint(Factory.make(0),Factory.reference_solution(0)).is_empty(),"no hint on a solved board")
    print("Hint coverage: %d of %d boards have at least one hint step (%d steps total)"%[hinted_levels,Factory.COUNT,hint_total])

    print("Rules: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
