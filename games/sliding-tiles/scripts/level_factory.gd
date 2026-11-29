extends RefCounted
## Sixty original reversible 3x3 sliding tile starts, verified shortest
## solution depths rise gently to 28, with breathers at boards 9, 18, 27, 36,
## 45 and 54 (see tools/levelgen/sliding-tiles.py breather_order). No hidden or
## impossible scrambles.
const COUNT:int=60
const FIXTURES:Array=[
    {"name":"First Shift","initial":[0,2,3,1,4,5,7,8,6],"reference":[3,4,5,8],"depth":4},
    {"name":"Little Square","initial":[0,1,3,8,2,5,4,7,6],"reference":[1,4,3,6,7,4,5,8],"depth":8},
    {"name":"Across the Grid","initial":[4,1,2,7,0,6,5,8,3],"reference":[5,8,7,6,3,0,1,2,5,4,7,8],"depth":12},
    {"name":"The Gentle Window","initial":[2,4,3,0,5,8,1,6,7],"reference":[4,7,8,5,4,3,6,7,4,1,0,3,4,7,8],"depth":15},
    {"name":"The Patient Acorn","initial":[8,0,3,2,5,6,1,4,7],"reference":[0,3,6,7,8,5,4,1,0,3,6,7,4,5,8],"depth":15},
    {"name":"Copper Latch","initial":[2,3,5,4,1,0,7,6,8],"reference":[8,7,6,3,4,5,2,1,0,3,6,7,4,5,8],"depth":15},
    {"name":"Sunny Pebble","initial":[2,3,5,4,1,6,8,7,0],"reference":[7,6,3,4,7,8,5,2,1,0,3,6,7,4,5,8],"depth":16},
    {"name":"The Windy Window","initial":[1,3,8,2,7,5,0,4,6],"reference":[7,4,3,6,7,8,5,2,1,4,5,8,7,4,5,8],"depth":16},
    {"name":"Pebble Steps","initial":[1,3,6,4,2,8,7,5,0],"reference":[5,2,1,4,7,8],"depth":6},
    {"name":"The Quiet Bridge","initial":[1,5,6,7,0,3,2,4,8],"reference":[7,6,3,4,5,2,1,4,7,8,5,2,1,4,5,8],"depth":16},
    {"name":"The Gentle Hedge","initial":[8,1,6,0,3,5,4,7,2],"reference":[0,1,4,3,6,7,8,5,4,7,8,5,2,1,4,7,8],"depth":17},
    {"name":"Long Quilt","initial":[1,6,8,2,7,0,4,5,3],"reference":[8,7,4,5,2,1,4,3,6,7,8,5,2,1,4,7,8],"depth":17},
    {"name":"Dappled Orchard","initial":[5,1,3,0,4,2,6,7,8],"reference":[4,5,8,7,6,3,0,1,4,7,8,5,4,3,6,7,8],"depth":17},
    {"name":"The Sunny Turn","initial":[7,1,5,2,8,3,4,0,6],"reference":[4,1,0,3,4,1,2,5,8,7,4,1,0,3,6,7,8],"depth":17},
    {"name":"The Steady Window","initial":[0,6,3,5,1,8,4,2,7],"reference":[1,4,7,6,3,0,1,4,3,6,7,8,5,4,3,6,7,8],"depth":18},
    {"name":"Patient Cedar","initial":[1,6,8,4,5,7,0,3,2],"reference":[3,4,7,8,5,2,1,4,7,8,5,2,1,4,3,6,7,8],"depth":18},
    {"name":"Quiet Corner","initial":[4,5,3,1,8,2,0,7,6],"reference":[7,4,3,0,1,4,5,8,7,6,3,0,1,4,3,6,7,8],"depth":18},
    {"name":"The Quiet Turn","initial":[4,2,3,5,0,1,7,8,6],"reference":[5,2,1,4,3,0,1,2,5,8],"depth":10},
    {"name":"Silver Willow","initial":[2,3,0,1,5,4,7,6,8],"reference":[1,0,3,6,7,4,5,8,7,6,3,4,5,8,7,4,5,8],"depth":18},
    {"name":"The Brass Hedge","initial":[1,0,2,3,5,8,7,4,6],"reference":[4,5,8,7,4,3,6,7,8,5,4,7,6,3,4,1,2,5,8],"depth":19},
    {"name":"The Steady Quilt","initial":[7,0,3,8,4,1,5,2,6],"reference":[4,7,6,3,0,1,4,5,2,1,4,7,6,3,0,1,2,5,8],"depth":19},
    {"name":"Clever Quilt","initial":[4,6,3,7,1,0,2,5,8],"reference":[2,1,4,5,8,7,6,3,0,1,4,7,8,5,2,1,4,7,8],"depth":19},
    {"name":"Mossy Hedge","initial":[7,5,1,4,3,0,2,8,6],"reference":[4,1,2,5,4,3,6,7,4,3,0,1,4,7,6,3,4,5,8],"depth":19},
    {"name":"The Brass Garden","initial":[0,2,8,1,4,3,5,6,7],"reference":[1,2,5,8,7,4,1,0,3,6,7,4,5,8,7,4,3,6,7,8],"depth":20},
    {"name":"Steady Cedar","initial":[7,1,0,2,3,4,8,5,6],"reference":[5,4,3,0,1,4,7,6,3,0,1,2,5,4,1,0,3,4,5,8],"depth":20},
    {"name":"The Amber Turn","initial":[2,3,4,5,7,6,8,1,0],"reference":[5,2,1,0,3,4,7,6,3,4,5,2,1,0,3,4,1,2,5,8],"depth":20},
    {"name":"Last Move","initial":[0,5,2,8,4,3,1,7,6],"reference":[1,4,3,6,7,4,1,0,3,4,1,2,5,8],"depth":14},
    {"name":"Copper Quilt","initial":[8,2,0,5,7,3,4,6,1],"reference":[5,8,7,4,5,2,1,0,3,4,1,0,3,6,7,4,1,2,5,8],"depth":20},
    {"name":"Tidy Pocket","initial":[4,0,8,3,7,5,1,6,2],"reference":[2,5,8,7,4,1,0,3,6,7,4,1,0,3,4,5,2,1,4,5,8],"depth":21},
    {"name":"Hollow Quilt","initial":[2,0,5,3,7,6,4,8,1],"reference":[2,5,8,7,4,3,0,1,4,5,2,1,0,3,4,1,0,3,6,7,8],"depth":21},
    {"name":"Early Harbor","initial":[1,3,4,0,6,5,8,7,2],"reference":[6,7,4,3,0,1,2,5,8,7,4,1,0,3,4,5,2,1,4,5,8],"depth":21},
    {"name":"The Clever Window","initial":[7,0,5,8,2,1,4,6,3],"reference":[2,5,4,1,2,5,8,7,6,3,0,1,4,7,6,3,4,1,2,5,8],"depth":21},
    {"name":"The Hollow Turn","initial":[0,6,2,3,4,8,5,1,7],"reference":[3,4,7,6,3,4,7,8,5,2,1,0,3,6,7,4,5,2,1,4,7,8],"depth":22},
    {"name":"Tidy Window","initial":[4,7,6,5,3,1,0,8,2],"reference":[3,4,1,0,3,4,5,8,7,6,3,4,1,0,3,4,5,2,1,4,7,8],"depth":22},
    {"name":"Amber Orchard","initial":[2,7,4,8,5,6,0,1,3],"reference":[7,4,5,8,7,4,1,2,5,8,7,4,3,6,7,4,1,0,3,4,5,8],"depth":22},
    {"name":"Copper Hedge","initial":[2,1,3,5,8,4,7,0,6],"reference":[4,1,0,3,4,5,2,1,0,3,4,1,2,5,8],"depth":15},
    {"name":"Gentle Window","initial":[5,3,8,2,0,1,7,4,6],"reference":[7,8,5,2,1,0,3,4,7,8,5,4,7,6,3,4,1,0,3,6,7,8],"depth":22},
    {"name":"Dappled Window","initial":[4,3,7,0,8,2,6,1,5],"reference":[4,7,8,5,2,1,4,5,8,7,6,3,4,5,8,7,6,3,0,1,4,5,8],"depth":23},
    {"name":"Tidy Quilt","initial":[6,2,8,7,1,3,5,0,4],"reference":[6,3,4,5,2,1,0,3,6,7,8,5,4,1,2,5,4,7,6,3,4,7,8],"depth":23},
    {"name":"The Mossy Ribbon","initial":[2,4,6,8,1,0,5,7,3],"reference":[4,3,6,7,4,3,0,1,2,5,8,7,4,1,2,5,4,3,0,1,4,7,8],"depth":23},
    {"name":"The Long Bramble","initial":[8,1,6,7,3,2,4,0,5],"reference":[4,3,0,1,2,5,8,7,4,3,6,7,4,5,8,7,4,1,2,5,4,7,8],"depth":23},
    {"name":"Nimble Orchard","initial":[3,6,1,5,2,7,8,4,0],"reference":[5,4,1,2,5,4,3,0,1,4,3,6,7,8,5,4,3,6,7,4,1,2,5,8],"depth":24},
    {"name":"The Hollow Corner","initial":[0,4,5,6,7,3,1,2,8],"reference":[3,6,7,4,1,0,3,4,1,2,5,4,1,0,3,6,7,4,3,0,1,4,7,8],"depth":24},
    {"name":"The Long Meadow","initial":[8,3,0,1,2,4,6,5,7],"reference":[1,4,5,8,7,4,5,2,1,0,3,4,7,6,3,4,1,2,5,8,7,4,5,8],"depth":24},
    {"name":"The Tidy Bridge","initial":[5,0,2,7,8,3,1,4,6],"reference":[4,3,6,7,4,1,0,3,6,7,4,1,2,5,8],"depth":15},
    {"name":"The Velvet Cedar","initial":[0,8,4,2,7,5,1,6,3],"reference":[3,4,1,2,5,8,7,4,1,2,5,8,7,4,3,6,7,4,1,0,3,6,7,8],"depth":24},
    {"name":"The Tidy Bramble","initial":[6,4,2,8,5,7,3,0,1],"reference":[6,3,4,5,8,7,6,3,4,5,8,7,6,3,4,1,0,3,4,1,2,5,4,7,8],"depth":25},
    {"name":"The Long Pocket","initial":[2,0,1,5,4,7,3,6,8],"reference":[4,5,8,7,6,3,4,7,8,5,4,7,6,3,0,1,2,5,4,3,0,1,4,7,8],"depth":25},
    {"name":"The Steady Turn","initial":[7,5,4,3,2,0,1,6,8],"reference":[4,7,6,3,0,1,2,5,4,7,6,3,4,7,8,5,4,1,0,3,4,1,2,5,8],"depth":25},
    {"name":"The Dappled Hedge","initial":[7,5,6,8,4,0,3,2,1],"reference":[2,1,4,7,8,5,4,7,6,3,0,1,4,7,6,3,0,1,2,5,4,1,2,5,8],"depth":25},
    {"name":"The Early Pebble","initial":[6,5,3,1,2,4,8,7,0],"reference":[5,2,1,4,7,8,5,2,1,0,3,4,7,6,3,4,5,8,7,4,1,2,5,4,7,8],"depth":26},
    {"name":"The Copper Pocket","initial":[7,5,0,1,8,4,6,2,3],"reference":[1,0,3,4,7,8,5,4,1,2,5,8,7,6,3,4,5,8,7,6,3,4,1,2,5,8],"depth":26},
    {"name":"Quiet Quilt","initial":[4,5,2,6,1,7,3,8,0],"reference":[5,2,1,4,3,0,1,2,5,4,7,6,3,4,7,8,5,4,3,6,7,4,1,2,5,8],"depth":26},
    {"name":"The Mossy Willow","initial":[3,8,0,1,6,2,4,7,5],"reference":[1,0,3,6,7,4,5,2,1,4,5,8,7,4,5,8],"depth":16},
    {"name":"The Silver Pocket","initial":[0,7,6,4,8,3,2,5,1],"reference":[3,6,7,4,1,0,3,4,5,8,7,6,3,0,1,4,5,2,1,4,3,0,1,4,7,8],"depth":26},
    {"name":"The Nimble Thimble","initial":[3,0,7,5,8,4,2,6,1],"reference":[4,5,8,7,4,1,0,3,6,7,4,5,2,1,0,3,4,5,8,7,4,1,0,3,6,7,8],"depth":27},
    {"name":"The Winding Corner","initial":[4,5,8,0,7,6,1,2,3],"reference":[4,7,8,5,4,7,6,3,0,1,2,5,4,7,6,3,4,1,0,3,6,7,4,1,2,5,8],"depth":27},
    {"name":"Long Window","initial":[6,5,4,0,7,2,3,8,1],"reference":[0,1,2,5,8,7,6,3,4,5,8,7,6,3,4,1,0,3,4,5,8,7,4,1,2,5,8],"depth":27},
    {"name":"The Early Thimble","initial":[5,7,1,6,8,0,3,2,4],"reference":[4,7,8,5,4,3,0,1,2,5,4,3,0,1,4,7,6,3,4,7,8,5,4,1,2,5,8],"depth":27},
    {"name":"Silver Lantern","initial":[8,6,5,1,3,4,2,7,0],"reference":[5,4,1,0,3,4,7,6,3,4,7,8,5,4,7,6,3,4,1,2,5,8,7,4,1,2,5,8],"depth":28}
]
static func make(index:int)->Dictionary:
    var x:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]
    return {"name":x["name"],"size":3,"initial":x["initial"].duplicate(),"minimum":x["depth"]}
static func reference_moves(index:int)->Array:
    return FIXTURES[clampi(index,0,COUNT-1)]["reference"].duplicate()
static func reference_solution(_index:int)->Array:
    return [1,2,3,4,5,6,7,8,0]
