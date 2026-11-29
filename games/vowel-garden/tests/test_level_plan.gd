extends SceneTree
## Idea schedule (QA L5 and G6) for Vowel Garden. Walks boards 1..COUNT in order, using
## the idea tags computed from each board's data (scripts/level_plan.gd).
const Factory=preload("res://scripts/level_factory.gd")
const Plan=preload("res://scripts/level_plan.gd")
const MAX_GAP:int=12
const ENDGAME:int=12
var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+what)


func _initialize()->void:
    var count:int=Factory.COUNT
    var seen:Dictionary={}
    var board_one:int=-1
    var fewest:int=999
    var intros:Array=[]
    var tag_counts:Array=[]
    for i in range(count):
        var board:Dictionary=Factory.make(i)
        var label:String="board %d (%s)"%[i+1,str(board["name"])]
        var tags:Array=Plan.ideas_in(board)
        tag_counts.append(tags.size())
        fewest=mini(fewest,tags.size())
        if i==0:board_one=tags.size()
        var fresh:Array=[]
        for tag in tags:
            expect(Plan.IDEA_NAMES.has(tag),label+" tag %s has a name"%tag)
            if not seen.has(tag):fresh.append(tag)
        expect(fresh.size()<=1,label+" adds %d new ideas (at most one)"%fresh.size())
        for tag in fresh:
            seen[tag]=true
            intros.append([i+1,tag])
            print("board %3d  new idea: %-15s %s"%[i+1,tag,str(Plan.IDEA_NAMES[tag])])
    expect(board_one==fewest,"board 1 has the fewest ideas (%d of min %d)"%[board_one,fewest])
    var last:int=1
    for pair in intros:
        expect(int(pair[0])-last<=MAX_GAP,"gap before board %d is at most %d"%[int(pair[0]),MAX_GAP])
        last=int(pair[0])
    expect(not intros.is_empty(),"at least one idea is introduced")
    if not intros.is_empty():
        expect(int(intros[intros.size()-1][0])>=count-ENDGAME,"last idea at board %d or later (from %d)"%[int(intros[intros.size()-1][0]),count-ENDGAME])
    expect(seen.size()==Plan.IDEA_NAMES.size(),"every named idea is introduced (%d of %d)"%[seen.size(),Plan.IDEA_NAMES.size()])
    var listing:PackedStringArray=PackedStringArray()
    for c in tag_counts:listing.append(str(c))
    print("Ideas per board: "+" ".join(listing))
    print("Ideas: %d introduced over %d boards; gaps are at most %d"%[intros.size(),count,MAX_GAP])
    print("Level plan: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
