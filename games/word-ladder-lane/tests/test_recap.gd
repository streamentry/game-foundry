extends SceneTree
## Headless checks for scripts/recap.gd over every shipped board, using the
## reference solution: route shape, dead-end counts, summary stability, and
## blank-entry and pluralisation behaviour.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Recap=preload("res://scripts/recap.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func one_letter(a:String,b:String)->bool:
    if a.length()!=4 or b.length()!=4:return false
    var diff:int=0
    for i in range(4):
        if a[i]!=b[i]:diff+=1
    return diff==1

func _initialize()->void:
    for i in range(Factory.COUNT):
        var level:Dictionary=Factory.make(i)
        var entries:Array=Factory.reference_solution(i)
        var moves:int=int(level["moves"])
        var words:Array=level["words"]
        var label:String="board %d" % i
        expect(Rules.complete(level,entries),label+": reference solution is complete")
        var route:PackedStringArray=Recap.route_words(level,entries)
        expect(route.size()==moves+1,label+": route has moves+1 words")
        if route.size()>0:
            expect(route[0]==str(level["start"]),label+": route starts at start")
            expect(route[route.size()-1]==str(level["goal"]),label+": route ends at goal")
        for j in range(1,route.size()):
            expect(one_letter(route[j-1],route[j]),label+": consecutive route words differ by one letter")
        expect(Recap.dead_end_count(level,entries)==words.size()-moves,label+": dead-end count is words - moves")
        var text:String=Recap.summary(level,entries)
        expect(text!="",label+": summary is non-empty")
        expect(text.contains(str(level["goal"])),label+": summary contains goal")
        expect(text==Recap.summary(level,entries),label+": summary is deterministic")
        var blank:Array=Rules.blank(level)
        expect(Recap.summary(level,blank)=="",label+": blank entries give empty summary")

    expect(Recap.dead_end_text(0)=="",'dead_end_text(0) is ""')
    expect(Recap.dead_end_text(1).contains("1 dead-end card."),"dead_end_text(1) uses singular")
    expect(Recap.dead_end_text(3).contains("3 dead-end cards."),"dead_end_text(3) uses plural")

    print("test_recap: %d checks, %d failures" % [checks,failures])
    quit(1 if failures>0 else 0)
