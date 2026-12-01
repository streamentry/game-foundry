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

## Board key under one of the eight square symmetries (0..7), row-major.
static func _map(t:int,r:int,c:int,n:int)->Vector2i:
    match t:
        0:return Vector2i(r,c)
        1:return Vector2i(c,r)
        2:return Vector2i(r,n-1-c)
        3:return Vector2i(n-1-r,c)
        4:return Vector2i(n-1-r,n-1-c)
        5:return Vector2i(c,n-1-r)
        6:return Vector2i(n-1-c,r)
    return Vector2i(n-1-c,n-1-r)

## Smallest layout string over all eight symmetries, so rotated or mirrored copies match.
static func _canonical(types:Array,n:int)->String:
    var best:String=""
    for t in range(8):
        var parts:PackedStringArray=PackedStringArray()
        parts.resize(n*n)
        for idx in range(n*n):
            var r:int=int(idx/n)
            var c:int=idx%n
            var target:Vector2i=_map(t,r,c,n)
            parts[target.x*n+target.y]=str(types[idx])
        var key:String="".join(parts)
        if best=="" or key<best:
            best=key
    return best

func _initialize()->void:
    expect(Factory.COUNT>=50,"at least 50 levels")
    expect(Factory.COUNT==100,"catalogue holds the 100 verified levels")
    var names:Dictionary={}
    var signatures:Dictionary={}
    var layouts:Dictionary={}
    for index in range(Factory.COUNT):
        var board:Dictionary=Factory.make(index)
        var label:String="level %d"%(index+1)
        expect(Rules.valid_level(board),label+" is a valid board")
        expect(int(board["size"])>=3 and int(board["size"])<=5,label+" uses a supported size")
        var answer:Array=Factory.reference_solution(index)
        expect(Rules.complete(board,answer),label+" reference solution is accepted as solved")
        expect(not Rules.complete(board,Rules.blank(board)),label+" starts unsolved")
        var name:String=str(board["name"])
        expect(not names.has(name),label+" name is unique")
        names[name]=true
        var signature:String=str(board["size"])+str(board["types"])+str(board["initial"])
        expect(not signatures.has(signature),label+" data is unique")
        signatures[signature]=true
        var layout:String=_canonical(board["types"],int(board["size"]))
        expect(not layouts.has(layout),label+" is not a rotation or reflection of another level")
        layouts[layout]=true
    print("Levels: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
