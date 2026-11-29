extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const LevelData=preload("res://scripts/level_data.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,what:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+what)

func _grid(mask:Array,n:int)->Array:
    var out:Array=[]
    for r in range(n):
        out.append(mask.slice(r*n,(r+1)*n))
    return out

func _rotate(g:Array,n:int)->Array:
    var out:Array=[]
    for r in range(n):
        var row:Array=[]
        for c in range(n):
            row.append(g[n-1-c][r])
        out.append(row)
    return out

func _reflect(g:Array,n:int)->Array:
    var out:Array=[]
    for r in range(n):
        out.append(g[r].duplicate())
        out[r].reverse()
    return out

## Smallest string over the eight rotations and reflections of a board.
func _canonical(mask:Array,n:int)->String:
    var g:Array=_grid(mask,n)
    var best:String=""
    for turn in range(4):
        for form in [g,_reflect(g,n)]:
            var text:String=str(form)
            if best=="" or text<best:best=text
        g=_rotate(g,n)
    return best

func _initialize()->void:
    expect(Factory.COUNT>=50,"COUNT is at least 50")
    expect(Factory.COUNT==130,"COUNT is 130")
    expect(LevelData.FIXTURES.size()==Factory.COUNT,"level data size matches COUNT")
    var names:Dictionary={}
    var signatures:Dictionary={}
    var canonical_forms:Dictionary={}
    for index in range(Factory.COUNT):
        var board:Dictionary=Factory.make(index)
        expect(Rules.valid_level(board),"level %d structure valid"%(index+1))
        var wanted_side:int=5 if index<60 else 6
        expect(int(board["size"])==wanted_side,"level %d uses the %dx%d ramp band"%[index+1,wanted_side,wanted_side])
        var answer:Array=Factory.reference_solution(index)
        expect(Rules.valid_entries(board,answer),"level %d reference solution is a valid state"%(index+1))
        expect(Rules.complete(board,answer),"level %d reference solution is accepted as solved"%(index+1))
        expect(not Rules.complete(board,Rules.blank(board)),"level %d starts unsolved"%(index+1))
        expect(Rules.count_solutions(board,2)==1,"level %d has exactly one solution"%(index+1))
        var name:String=str(board["name"])
        expect(not names.has(name),"level %d name is unique"%(index+1))
        names[name]=true
        var signature:String=str(board["rows"])+"|"+str(board["cols"])+"|"+str(answer)
        expect(not signatures.has(signature),"level %d data is not identical to another level"%(index+1))
        signatures[signature]=true
        var form:String=_canonical(answer,int(board["size"]))
        expect(not canonical_forms.has(form),"level %d is not a rotation or reflection of another level"%(index+1))
        canonical_forms[form]=true
    print("Levels: checks=%d failures=%d"%[checks,failures])
    quit(0 if failures==0 else 1)
