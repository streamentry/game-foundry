extends RefCounted
## Pipe Garden boards: 100 levels generated and verified by tools/levelgen/pipe-garden.py.
## Board 1 is 3x3; levels 2-11 are 4x4; levels 12-100 are 5x5. Breathers: 9, 18, 27, 36, 45, 54, 63, 72, 81, 90, 99. Each board has exactly one solution.
const Data=preload("res://scripts/level_data.gd")
const COUNT:int=100
static func make(index:int)->Dictionary:
    var x:Dictionary=Data.FIXTURES[clampi(index,0,COUNT-1)]
    return {"name":x["name"],"size":int(x.get("size",3)),"types":x["types"].duplicate(),"initial":x["initial"].duplicate()}
static func reference_solution(index:int)->Array:
    return Data.FIXTURES[clampi(index,0,COUNT-1)]["solution"].duplicate()
