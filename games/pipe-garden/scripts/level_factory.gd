extends RefCounted
## Pipe Garden boards: 60 levels generated and verified by tools/levelgen/pipe-garden.py.
## Levels 1, 3, 4 are 3x3; levels 2, 5, 6 and 7-30 are 4x4; levels 31-60 are 5x5. Each board has exactly one solution.
const Data=preload("res://scripts/level_data.gd")
const COUNT:int=60
static func make(index:int)->Dictionary:
    var x:Dictionary=Data.FIXTURES[clampi(index,0,COUNT-1)]
    return {"name":x["name"],"size":int(x.get("size",3)),"types":x["types"].duplicate(),"initial":x["initial"].duplicate()}
static func reference_solution(index:int)->Array:
    return Data.FIXTURES[clampi(index,0,COUNT-1)]["solution"].duplicate()
