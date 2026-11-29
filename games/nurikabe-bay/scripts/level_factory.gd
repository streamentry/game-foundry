extends RefCounted
## Original Nurikabe Bay boards, 4x4 through 7x7, in ramp order. Each board's
## solution was proven the only one by an exhaustive solver in
## tools/levelgen/nurikabe-bay.py; tests re-check every board.
const COUNT: int = 60
const FIXTURES: Array = [
	{"name":"Quiet Inlet","clues":[[4,2],[7,1],[13,2],[15,1]],"solution":45232},
	{"name":"Twilight Bay","clues":[[0,3],[8,2],[14,2]],"solution":21767},
	{"name":"Pebble Isle","size":4,"clues":[[1,2],[3,2],[14,2]],"solution":24746},
	{"name":"Stone Island","clues":[[1,2],[3,1],[8,4]],"solution":5899},
	{"name":"Shell Cove","clues":[[2,3],[4,2],[12,1]],"solution":5205},
	{"name":"Last Shore","clues":[[0,3],[9,1],[12,1],[15,2]],"solution":39431},
	{"name":"Gull Point","size":4,"clues":[[6,1],[8,2],[15,3]],"solution":51536},
	{"name":"Reed Shore","size":4,"clues":[[3,4],[10,1],[12,1]],"solution":5166},
	{"name":"Moss Shore","clues":[[0,1],[5,1],[7,4],[13,1]],"solution":43177},
	{"name":"Sandbar Pocket","size":4,"clues":[[3,3],[4,3]],"solution":2744},
	{"name":"Little Harbor","size":4,"clues":[[3,1],[8,4]],"solution":1832},
	{"name":"Driftwood Cove","size":4,"clues":[[4,5],[11,1],[13,1]],"solution":10295},
	{"name":"Kelp Bend","size":4,"clues":[[5,1],[13,2],[15,4]],"solution":47272},
	{"name":"Tidy Lagoon","size":4,"clues":[[5,2],[12,3],[15,1]],"solution":45408},
	{"name":"Willow Spit","size":5,"clues":[[0,1],[8,1],[14,5],[16,3]],"solution":26036545},
	{"name":"Copper Shore","size":5,"clues":[[6,1],[10,5],[14,3],[18,1]],"solution":3524416},
	{"name":"Ferry Bay","size":5,"clues":[[6,1],[8,1],[14,7],[15,1]],"solution":30327104},
	{"name":"Lantern Inlet","size":5,"clues":[[0,5],[3,2],[7,1],[13,2]],"solution":369849},
	{"name":"Anchor Reach","size":5,"clues":[[3,6],[7,2],[16,1]],"solution":869080},
	{"name":"Sunken Dune","size":5,"clues":[[6,7],[9,1],[12,3]],"solution":431719},
	{"name":"Bell Harbor","size":5,"clues":[[0,2],[7,1],[10,4],[14,3]],"solution":771715},
	{"name":"Ember Cove","size":5,"clues":[[6,3],[10,7],[19,1]],"solution":8095168},
	{"name":"Stilt Village","size":5,"clues":[[1,1],[8,1],[14,2],[22,6]],"solution":8079618},
	{"name":"Otter Bend","size":5,"clues":[[6,2],[10,3],[17,2],[24,4]],"solution":22726336},
	{"name":"Harbor Bar","size":5,"clues":[[6,1],[8,1],[16,1],[22,6]],"solution":30228800},
	{"name":"Fog Inlet","size":5,"clues":[[1,3],[9,3],[10,3],[23,1]],"solution":8482311},
	{"name":"Salt Meadow","size":5,"clues":[[1,1],[3,1],[10,7],[18,2]],"solution":7711754},
	{"name":"Tern Island","size":5,"clues":[[4,1],[6,5],[12,5]],"solution":471159},
	{"name":"Shallow Mere","size":5,"clues":[[0,1],[4,4],[13,4],[21,1]],"solution":2374173},
	{"name":"Boathouse Reach","size":5,"clues":[[1,4],[11,1],[15,3],[23,2]],"solution":11831566},
	{"name":"Seal Rock","size":5,"clues":[[1,6],[8,2],[16,1],[23,1]],"solution":8463719},
	{"name":"Barley Shore","size":5,"clues":[[2,3],[4,1],[11,3],[22,3]],"solution":14694423},
	{"name":"Fern Hollow Bay","size":5,"clues":[[3,1],[10,4],[16,4]],"solution":468073},
	{"name":"Pier Tangle","size":5,"clues":[[0,2],[7,1],[14,2],[22,4]],"solution":12796577},
	{"name":"Ripple Ledge","size":5,"clues":[[2,4],[9,2],[17,2],[20,1]],"solution":1444564},
	{"name":"Heron Bank","size":5,"clues":[[2,3],[8,1],[16,1],[19,5]],"solution":30212422},
	{"name":"Sea Lantern Cove","size":5,"clues":[[4,5],[11,2],[13,2],[23,1]],"solution":8480799},
	{"name":"Drift Point","size":5,"clues":[[5,4],[7,2],[20,2],[23,2]],"solution":11799969},
	{"name":"Maple Strand","size":5,"clues":[[2,1],[8,1],[16,4],[24,4]],"solution":26021156},
	{"name":"Lamp Isle","size":5,"clues":[[0,2],[7,3],[15,2],[24,2]],"solution":25272737},
	{"name":"Foam Bank","size":5,"clues":[[2,4],[14,1],[16,2],[23,2]],"solution":25379020},
	{"name":"Quay Corner","size":5,"clues":[[5,4],[8,1],[21,4],[23,2]],"solution":11895139},
	{"name":"Mussel Creek","size":5,"clues":[[7,3],[10,1],[16,2],[24,4]],"solution":17516166},
	{"name":"Sailcloth Bay","size":5,"clues":[[7,2],[9,2],[19,2],[22,3]],"solution":21693136},
	{"name":"Calm Lagoon","size":5,"clues":[[0,3],[4,2],[10,3],[18,2]],"solution":339479},
	{"name":"Tiller Inlet","size":5,"clues":[[6,4],[12,3],[21,2],[24,2]],"solution":28325217},
	{"name":"Glass Shoal","size":5,"clues":[[9,2],[12,4],[21,1],[23,4]],"solution":28056272},
	{"name":"Starling Spit","size":5,"clues":[[3,3],[13,3],[24,4]],"solution":31471630},
	{"name":"Pearl Shallows","size":6,"clues":[[0,5],[8,1],[11,2],[23,5],[25,1],[33,1]],"solution":43535056193},
	{"name":"Fishers Quay","size":6,"clues":[[1,3],[5,2],[9,3],[21,2],[25,2],[33,2]],"solution":25810193251},
	{"name":"Crane Island","size":6,"clues":[[4,4],[7,1],[17,4],[19,2],[28,1],[32,1]],"solution":4599808188},
	{"name":"Mist Harbor","size":6,"clues":[[3,2],[6,2],[15,2],[19,4],[26,1],[28,1]],"solution":1426948312},
	{"name":"Amber Strand","size":6,"clues":[[3,1],[7,1],[12,4],[17,2],[26,5]],"solution":489592968},
	{"name":"Long Lagoon","size":6,"clues":[[1,5],[8,3],[10,1],[23,4],[25,1]],"solution":981783875},
	{"name":"Still Waters","size":6,"clues":[[5,3],[13,5],[16,2],[18,2],[32,1],[34,1]],"solution":21497211312},
	{"name":"Morning Reef","size":6,"clues":[[0,1],[3,2],[14,2],[22,3],[25,2],[33,2]],"solution":25874752525},
	{"name":"Gull Crossing","size":6,"clues":[[3,3],[13,2],[15,2],[27,5],[29,1],[30,2]],"solution":14714773688},
	{"name":"Cedar Shore","size":6,"clues":[[5,5],[13,3],[23,4],[27,2]],"solution":445358142},
	{"name":"Lighthouse Bay","size":6,"clues":[[7,1],[21,6],[23,4],[28,1],[31,2]],"solution":6723127968},
	{"name":"Wren Point","size":6,"clues":[[14,4],[18,6],[25,1],[27,2],[29,1]],"solution":9294959687}
]
static func make(index: int) -> Dictionary:
    var source: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]
    return {"name": source["name"], "size": int(source.get("size", 4)),
        "clues": source["clues"].duplicate(true)}
static func reference_solution(index: int) -> Array:
    var source: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]
    var side: int = int(source.get("size", 4))
    var mask: int = int(source["solution"])
    var result: Array = []
    for id in range(side * side):
        result.append(2 if (mask & (1 << id)) != 0 else 1)
    return result
