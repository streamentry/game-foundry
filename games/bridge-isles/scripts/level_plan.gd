extends RefCounted
const Rules = preload("res://scripts/rules.gd")
## Idea tags of a Bridge Isles board, computed from the board data. Mirror of
## tools/levelgen/bridge-isles.py tags(); tests/test_level_plan.gd walks the whole list.
## A level is a Dictionary with "nodes", "clues", "edges" and, for answer-based ideas,
## "bridges" (the reference strengths, 0 for an unbridged visible pair).

const IDEA_NAMES := {
    "islands_5": "five islands (the smallest map)", # z4: not ui
    "double": "a double bridge in the answer", # z4: not ui
    "clue_3": "an island numbered 3", # z4: not ui
    "junction_3": "an island that can join three neighbours", # z4: not ui
    "empty_pair": "a visible neighbour pair left unbridged", # z4: not ui
    "islands_6": "six islands", # z4: not ui
    "clue_4": "an island numbered 4", # z4: not ui
    "all_double": "an answer made only of double bridges", # z4: not ui
    "clue_5": "an island numbered 5", # z4: not ui
    "islands_7": "seven islands", # z4: not ui
    "junction_4": "an island that can join four neighbours", # z4: not ui
    "clue_6": "an island numbered 6", # z4: not ui
    "crossing": "two visible bridges that cross, so only one can be used", # z4: not ui
    "islands_8": "eight islands", # z4: not ui
    "clue_7": "an island numbered 7", # z4: not ui
    "clue_8": "an island numbered 8", # z4: not ui
}


static func ideas_in(level: Dictionary) -> Array:
    var nodes: Array = level["nodes"]
    var clues: Array = level["clues"]
    var edges: Array = level["edges"]
    var bridges: Array = level.get("bridges", [])
    var found: Dictionary = {"islands_%d" % nodes.size(): true}
    if bridges.size() == edges.size() and not bridges.is_empty():
        var doubles := 0
        var empty := false
        for value in bridges:
            if int(value) == 2:
                doubles += 1
            elif int(value) == 0:
                empty = true
        if doubles > 0:
            found["double"] = true
        if doubles == bridges.size():
            found["all_double"] = true
        if empty:
            found["empty_pair"] = true
    for value in clues:
        var k := int(value)
        if k >= 3:
            found["clue_%d" % k] = true
    var degree: Array = []
    degree.resize(nodes.size())
    degree.fill(0)
    for edge in edges:
        degree[int(edge[0])] += 1
        degree[int(edge[1])] += 1
    for d in degree:
        if int(d) >= 3:
            found["junction_3"] = true
        if int(d) >= 4:
            found["junction_4"] = true
    for i in range(edges.size()):
        for j in range(i + 1, edges.size()):
            if Rules.edge_crosses(level, i, j):
                found["crossing"] = true
    var tags: Array = found.keys()
    tags.sort()
    return tags
