extends RefCounted
## Sixty original 5x5 exact-fleet boards, ship lengths 3+2+1.
const COUNT: int = 60
const FIXTURES: Array = [
{"name":"Tiny Harbor","rows":[1,2,1,2,0],"cols":[3,0,3,0,0],"clues":[[0,2]],"solution":[2,5,7,10,15,17]},
{"name":"Quiet Anchorage","rows":[3,0,0,1,2],"cols":[1,2,1,0,2],"clues":[],"solution":[0,1,2,19,21,24]},
{"name":"Pine Fleet","rows":[0,0,3,1,2],"cols":[3,0,0,2,1],"clues":[],"solution":[10,13,14,15,20,23]},
{"name":"Blue Crossing","rows":[1,2,0,0,3],"cols":[2,1,1,1,1],"clues":[[2,2],[7,2],[20,1]],"solution":[0,8,9,20,21,22]},
{"name":"Old Lighthouse","rows":[4,0,0,2,0],"cols":[1,1,2,1,1],"clues":[[2,1],[3,1],[5,2],[10,2],[14,2],[23,2]],"solution":[0,2,3,4,16,17]},
{"name":"Last Voyage","rows":[1,1,1,3,0],"cols":[3,0,0,1,2],"clues":[],"solution":[4,5,10,15,18,19]},
{"name":"Gull Point","rows":[1,2,1,0,2],"cols":[4,1,0,1,0],"clues":[[0,1],[2,2],[4,2],[8,1],[9,2],[15,2],[21,1]],"solution":[0,5,8,10,20,21]},
{"name":"Salt Pier","rows":[1,2,1,1,1],"cols":[0,3,0,3,0],"clues":[[5,2],[10,2],[11,2],[13,1],[16,2],[22,2],[23,2]],"solution":[1,6,8,13,18,21]},
{"name":"Low Tide","rows":[0,1,3,0,2],"cols":[1,2,2,0,1],"clues":[[1,2],[2,2],[5,2],[8,2],[9,1],[12,1],[24,2]],"solution":[9,10,11,12,21,22]},
{"name":"Foghorn Bay","rows":[3,0,0,2,1],"cols":[1,1,2,0,2],"clues":[[1,1],[2,1],[5,2],[14,2],[22,2],[23,2]],"solution":[0,1,2,17,19,24]},
{"name":"Copper Buoy","rows":[2,1,0,0,3],"cols":[1,2,1,2,0],"clues":[[4,2],[8,1],[15,2],[16,2],[20,1],[23,2]],"solution":[1,3,8,20,21,22]},
{"name":"Driftwood Quay","rows":[1,0,0,1,4],"cols":[2,1,1,1,1],"clues":[[0,2],[2,2],[3,2],[10,2],[15,1],[19,2]],"solution":[1,15,20,22,23,24]},
{"name":"Moonlit Slip","rows":[2,0,2,1,1],"cols":[0,0,4,1,1],"clues":[[2,1],[10,2],[11,2],[18,2],[22,1],[23,2]],"solution":[2,3,12,14,17,22]},
{"name":"Windward Dock","rows":[3,1,1,1,0],"cols":[3,0,1,2,0],"clues":[[0,1],[2,1],[4,2],[19,2],[20,2]],"solution":[0,2,3,5,10,18]},
{"name":"Kelp Cove","rows":[0,1,2,1,2],"cols":[3,0,1,2,0],"clues":[[0,2],[5,2],[8,1],[23,2],[24,2]],"solution":[8,10,13,15,20,22]},
{"name":"Tern Rock","rows":[1,0,3,0,2],"cols":[0,1,2,2,1],"clues":[[1,1],[8,2],[11,2],[21,2],[23,1]],"solution":[1,12,13,14,22,23]},
{"name":"Harbor Chain","rows":[1,0,1,2,2],"cols":[2,0,0,0,4],"clues":[[2,2],[12,2],[14,1],[15,1],[18,2]],"solution":[4,14,15,19,20,24]},
{"name":"Sailcloth Row","rows":[0,1,3,1,1],"cols":[1,2,0,0,3],"clues":[[4,2],[10,1],[16,2],[20,2],[23,2]],"solution":[9,10,11,14,19,21]},
{"name":"Signal Flag","rows":[2,2,1,0,1],"cols":[3,0,0,2,1],"clues":[[6,2],[9,2],[17,2],[18,2]],"solution":[0,3,5,8,10,24]},
{"name":"Lantern Mole","rows":[2,1,0,3,0],"cols":[2,1,1,2,0],"clues":[[4,2],[13,2],[18,1],[19,2]],"solution":[0,3,5,16,17,18]},
{"name":"Breakwater","rows":[0,2,2,1,1],"cols":[3,0,0,0,3],"clues":[[0,2],[9,1],[15,2],[16,2]],"solution":[5,9,10,14,19,20]},
{"name":"Eastern Berth","rows":[0,2,3,1,0],"cols":[3,0,2,0,1],"clues":[[6,2],[14,1],[17,2],[19,2]],"solution":[5,7,10,12,14,15]},
{"name":"Morning Mast","rows":[2,1,2,1,0],"cols":[0,0,3,0,3],"clues":[[4,1],[9,2],[14,1],[19,1]],"solution":[2,4,7,12,14,19]},
{"name":"Stone Jetty","rows":[2,2,1,0,1],"cols":[0,0,3,0,3],"clues":[[10,2],[11,2],[18,2],[22,2]],"solution":[2,4,7,9,12,24]},
{"name":"Fog Bell","rows":[0,2,1,2,1],"cols":[0,3,0,0,3],"clues":[[4,2],[15,2],[21,2]],"solution":[6,9,11,16,19,24]},
{"name":"Anchor Hill","rows":[1,0,1,1,3],"cols":[3,1,0,1,1],"clues":[[8,2],[10,1],[22,2]],"solution":[1,10,15,20,23,24]},
{"name":"Wren Harbor","rows":[1,2,1,1,1],"cols":[2,0,3,0,1],"clues":[[7,2],[11,2],[17,1]],"solution":[0,5,9,12,17,22]},
{"name":"Tidewater Way","rows":[0,3,1,0,2],"cols":[2,1,1,1,1],"clues":[[0,2],[20,1],[24,2]],"solution":[7,8,9,10,20,21]},
{"name":"Cable Reach","rows":[0,2,1,0,3],"cols":[1,0,1,1,3],"clues":[[5,1],[16,2],[19,2]],"solution":[5,9,14,22,23,24]},
{"name":"Rope Walk","rows":[0,1,2,0,3],"cols":[0,2,1,1,2],"clues":[[7,2],[8,2],[24,1]],"solution":[6,11,14,22,23,24]},
{"name":"Pilot House","rows":[0,0,1,1,4],"cols":[2,0,2,1,1],"clues":[[9,2],[19,2],[23,1]],"solution":[12,15,20,22,23,24]},
{"name":"Seaglass Inlet","rows":[1,0,3,0,2],"cols":[1,1,2,1,1],"clues":[[0,2],[8,2],[23,2]],"solution":[2,12,13,14,20,21]},
{"name":"Ember Quay","rows":[1,2,0,0,3],"cols":[0,1,1,2,2],"clues":[[8,1],[14,2]],"solution":[1,8,9,22,23,24]},
{"name":"Hollow Keel","rows":[2,1,1,1,1],"cols":[1,2,0,0,3],"clues":[[0,1],[19,1]],"solution":[0,1,9,14,19,21]},
{"name":"Sandbar Lane","rows":[1,2,0,0,3],"cols":[1,0,1,1,3],"clues":[[13,2],[20,2]],"solution":[4,5,9,22,23,24]},
{"name":"Crab Pot","rows":[2,1,2,1,0],"cols":[1,1,1,0,3],"clues":[[2,1],[5,2]],"solution":[1,2,9,10,14,19]},
{"name":"North Slip","rows":[2,0,3,0,1],"cols":[0,1,1,2,2],"clues":[[12,1],[21,2]],"solution":[3,4,11,12,13,24]},
{"name":"Gannet Bay","rows":[0,4,0,2,0],"cols":[1,0,1,2,2],"clues":[[8,1],[15,2]],"solution":[5,7,8,9,18,19]},
{"name":"Coral Steps","rows":[3,0,1,0,2],"cols":[0,2,2,2,0],"clues":[[2,1],[11,2]],"solution":[1,2,3,13,21,22]},
{"name":"Ferry Light","rows":[1,2,2,1,0],"cols":[3,0,1,0,2],"clues":[[3,2],[7,1]],"solution":[0,5,7,10,14,19]},
{"name":"Cormorant Reach","rows":[1,2,1,2,0],"cols":[0,3,0,3,0],"clues":[[1,2]],"solution":[3,6,8,11,16,18]},
{"name":"Driftline","rows":[2,2,1,0,1],"cols":[2,0,0,3,1],"clues":[[23,2]],"solution":[0,3,5,8,13,24]},
{"name":"Smooth Water","rows":[0,1,3,1,1],"cols":[0,1,2,0,3],"clues":[[3,2]],"solution":[9,11,12,14,19,22]},
{"name":"Saltmarsh","rows":[0,4,1,0,1],"cols":[2,1,1,1,1],"clues":[[5,1]],"solution":[5,7,8,9,10,21]},
{"name":"Patchwork Dock","rows":[4,1,0,0,1],"cols":[2,0,1,2,1],"clues":[[18,2]],"solution":[0,2,3,4,5,23]},
{"name":"Paper Boats","rows":[0,0,3,0,3],"cols":[0,2,2,1,1],"clues":[[13,1]],"solution":[11,12,13,21,22,24]},
{"name":"Shell Harbor","rows":[0,2,2,2,0],"cols":[2,0,3,0,1],"clues":[[5,2]],"solution":[7,9,10,12,15,17]},
{"name":"Bell Buoy","rows":[1,1,1,1,2],"cols":[3,1,1,0,1],"clues":[[23,2]],"solution":[0,5,10,19,21,22]},
{"name":"Quayside Dawn","rows":[1,1,1,1,2],"cols":[0,3,0,3,0],"clues":[[8,1]],"solution":[3,8,11,16,21,23]},
{"name":"Cliffside Mooring","rows":[1,0,0,1,4],"cols":[1,1,1,0,3],"clues":[[19,1]],"solution":[4,19,20,21,22,24]},
{"name":"Little Fleet","rows":[1,1,1,0,3],"cols":[0,1,4,0,1],"clues":[],"solution":[2,7,12,21,22,24]},
{"name":"Still Lagoon","rows":[1,0,2,0,3],"cols":[0,1,1,3,1],"clues":[],"solution":[3,13,14,21,22,23]},
{"name":"Brass Compass","rows":[1,3,1,0,1],"cols":[1,2,0,3,0],"clues":[],"solution":[3,5,6,8,13,21]},
{"name":"Oyster Bank","rows":[0,3,1,2,0],"cols":[1,2,2,0,1],"clues":[],"solution":[5,6,7,14,16,17]},
{"name":"Tall Ships","rows":[2,0,1,1,2],"cols":[1,2,0,0,3],"clues":[],"solution":[0,1,14,19,21,24]},
{"name":"Rain Pier","rows":[0,1,1,2,2],"cols":[3,0,1,2,0],"clues":[],"solution":[7,10,15,18,20,23]},
{"name":"Heron Wharf","rows":[2,0,3,0,1],"cols":[0,0,1,2,3],"clues":[],"solution":[3,4,12,13,14,24]},
{"name":"Driftless Bay","rows":[4,1,0,1,0],"cols":[2,1,1,0,2],"clues":[],"solution":[0,1,2,4,9,15]},
{"name":"Second Dock","rows":[1,3,1,0,1],"cols":[0,2,1,0,3],"clues":[],"solution":[4,6,7,9,14,21]},
{"name":"Last Light Pier","rows":[1,2,0,3,0],"cols":[1,0,2,2,1],"clues":[],"solution":[0,7,8,17,18,19]}
]
static func make(index:int)->Dictionary:
    var f:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]
    return {"name":f["name"],"size":5,"rows":f["rows"].duplicate(true),
        "cols":f["cols"].duplicate(true),"clues":f["clues"].duplicate(true),
        "fleet":[3,2,1]}
static func reference_solution(index:int)->Array:
    var f:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]
    var entries:Array=[]
    entries.resize(25)
    entries.fill(0)
    for pair in f["clues"]:
        entries[int(pair[0])]=int(pair[1])
    for id in f["solution"]:
        entries[int(id)]=1
    return entries
