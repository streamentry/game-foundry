extends RefCounted
## Idea tags for each Sliding Tiles board (QA L5 one idea at a time, G6 ideas keep
## arriving). The tags come from the board data only: the start, the stored minimum
## and the reference moves. tools/levelgen/sliding-tiles.py idea_tags() computes the
## same tags, and the generator checks the schedule before it writes the file.

const Rules=preload("res://scripts/rules.gd")

const DEPTH_STEPS:Array=[12,14,16,18,20,22,24,26]
## Shortest moves minus the summed tile distances at or above this count as a long way round.
const LONG_WAY:int=10

const IDEA_NAMES:Dictionary={
    "depth_12":"a shortest solution of 12 or more moves",  # z4: not ui
    "depth_14":"a shortest solution of 14 or more moves",  # z4: not ui
    "depth_16":"a shortest solution of 16 or more moves",  # z4: not ui
    "depth_18":"a shortest solution of 18 or more moves",  # z4: not ui
    "depth_20":"a shortest solution of 20 or more moves",  # z4: not ui
    "depth_22":"a shortest solution of 22 or more moves",  # z4: not ui
    "depth_24":"a shortest solution of 24 or more moves",  # z4: not ui
    "depth_26":"a shortest solution of 26 or more moves",  # z4: not ui
    "edge_gap":"the empty space starts on a middle edge cell",  # z4: not ui
    "centre_gap":"the empty space starts in the centre",  # z4: not ui
    "edge_line_home":"one outer row or column is already in order",  # z4: not ui
    "three_cycle":"exactly three squares are out of place (the gap counts), rotated together",  # z4: not ui
    "four_out":"exactly four squares are out of place (the gap counts)",  # z4: not ui
    "five_out":"exactly five squares are out of place (the gap counts)",  # z4: not ui
    "tile_returns":"a tile already in its place must leave it and come back",  # z4: not ui
    "long_way":"the solution is far longer than the tiles' distances",  # z4: not ui
}


## Idea tags of one board, in the order they are checked. `level` needs "initial",
## "minimum" and "reference" (Factory.make returns all three).
static func ideas_in(level:Dictionary)->Array:
    var start:Array=level["initial"]
    var depth:int=int(level["minimum"])
    var reference:Array=level["reference"]
    var goal:Array=Rules.GOAL
    var tags:Array=[]
    for k in DEPTH_STEPS:
        if depth>=k:tags.append("depth_%d"%k)
    var blank:int=start.find(0)
    if blank==4:tags.append("centre_gap")
    if blank in [1,3,5,7]:tags.append("edge_gap")
    if _outer_line_home(start,goal):tags.append("edge_line_home")
    var misplaced:int=0
    for p in range(9):
        if int(start[p])!=int(goal[p]):misplaced+=1
    if misplaced==3:tags.append("three_cycle")
    if misplaced==4:tags.append("four_out")
    if misplaced==5:tags.append("five_out")
    if _tile_returns(start,reference):tags.append("tile_returns")
    if depth-_manhattan(start,goal)>=LONG_WAY:tags.append("long_way")
    return tags


## True when the top row, bottom row, left column or right column is already in order.
static func _outer_line_home(start:Array,goal:Array)->bool:
    return _same(start,goal,[0,1,2]) or _same(start,goal,[6,7,8]) \
        or _same(start,goal,[0,3,6]) or _same(start,goal,[2,5,8])


static func _same(start:Array,goal:Array,cells:Array)->bool:
    for p in cells:
        if int(start[p])!=int(goal[p]):return false
    return true


## True when a tile that starts in its goal cell is slid out along the reference moves.
static func _tile_returns(start:Array,reference:Array)->bool:
    var correct:Dictionary={}
    for p in range(9):
        var value:int=int(start[p])
        if value!=0 and value==int(Rules.GOAL[p]):correct[value]=true
    var entries:Array=start.duplicate()
    for step in reference:
        var pos:int=int(step)
        if correct.has(int(entries[pos])):return true
        entries=Rules.moved(entries,pos)
        if entries.is_empty():return false
    return false


static func _manhattan(start:Array,goal:Array)->int:
    var total:int=0
    for p in range(9):
        var value:int=int(start[p])
        if value==0:continue
        var home:int=goal.find(value)
        total+=absi(_row(p)-_row(home))+absi(_col(p)-_col(home))
    return total


@warning_ignore("integer_division")
static func _row(p:int)->int:
    return p/3


static func _col(p:int)->int:
    return p%3
