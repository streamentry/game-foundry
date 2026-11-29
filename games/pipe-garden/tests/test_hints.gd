extends SceneTree
## Pipe Garden hints: every level can be finished by reveals alone, each reveal turns one
## pipe into its solution orientation, pipes are never called mistakes, and the real scene's
## Hint button nudges first, reveals second, and the reveal can be undone.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Hints=preload("res://scripts/hints.gd")
const HintLog=preload("res://scripts/hint_log.gd")
const Progress=preload("res://scripts/progress.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(180.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("hint test watchdog")
    quit(1)

func _clean()->void:
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

func _run()->void:
    _clean()
    # Pure: reveals alone finish every level, one pipe per reveal.
    for index in range(Factory.COUNT):
        var level:Dictionary=Factory.make(index)
        var solution:Array=Factory.reference_solution(index)
        var entries:Array=Rules.blank(level)
        var mismatched:int=0
        for i in range(solution.size()):
            if int(entries[i])!=int(solution[i]):
                mismatched+=1
        var steps:int=0
        var ok:bool=true
        while steps<=solution.size():
            var hint:Dictionary=Hints.next_hint(level,entries,solution)
            if hint["kind"]=="none":
                break
            if hint["kind"]!="reveal" or hint["cells"].size()!=1 \
                    or not hint["area"].has(hint["cells"][0]) \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok=false
                break
            var cell:int=int(hint["cells"][0])
            var before:Array=entries.duplicate()
            entries[cell]=int(hint["value"])
            var changed:int=0
            for i in range(entries.size()):
                if entries[i]!=before[i]:
                    changed+=1
            if changed!=1 or int(entries[cell])!=int(solution[cell]):
                ok=false
                break
            steps+=1
        expect(ok and Rules.complete(level,entries),"level %d: reveals alone solve it"%(index+1))
        expect(steps<=mismatched,"level %d: reveals (%d) not more than pipes to turn (%d)"%[index+1,steps,mismatched])
        expect(steps==mismatched,"level %d: one reveal per pipe that is not in place"%(index+1))

    # Pure: turns needed around the 1-based orientation cycle.
    expect(Hints.turns_needed("I",1,2)==1,"straight pipe turns once from 1 to 2")
    expect(Hints.turns_needed("L",4,1)==1,"corner pipe wraps from 4 to 1 in one turn")
    expect(Hints.turns_needed("E",2,1)==3,"end pipe needs three turns from 2 to 1")
    expect(Hints.turns_needed("L",3,3)==0,"a pipe already in place needs no turns")

    # Pure: pipes are never mistakes; a scrambled board gets a reveal and stays unchanged.
    var level0:Dictionary=Factory.make(0)
    var solution0:Array=Factory.reference_solution(0)
    var scrambled:Array=Rules.blank(level0)
    var before0:Array=scrambled.duplicate()
    var hint0:Dictionary=Hints.next_hint(level0,scrambled,solution0)
    expect(hint0["kind"]=="reveal","a scrambled board gets a reveal, not a mistake")
    expect(scrambled==before0,"asking for a hint changes nothing")
    expect(Hints.next_hint(level0,solution0,solution0)["kind"]=="none","a solved board has no hint")
    var rng:RandomNumberGenerator=RandomNumberGenerator.new()
    rng.seed=20261129
    var never_mistake:bool=true
    for index in range(Factory.COUNT):
        var level:Dictionary=Factory.make(index)
        var solution:Array=Factory.reference_solution(index)
        for trial in range(10):
            var entries:Array=[]
            for i in range(solution.size()):
                entries.append(rng.randi_range(1,Rules.orientation_count(str(level["types"][i]))))
            if str(Hints.next_hint(level,entries,solution)["kind"])=="mistake":
                never_mistake=false
    expect(never_mistake,"random boards never produce a mistake hint")

    # Scene: nudge, reveal, undo, solve note.
    var scene:Node=load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var buttons:Array=scene.find_children("*","Button",true,false).filter(
        func(b:Button)->bool: return b.text=="Hint")
    expect(buttons.size()==1,"one Hint button")
    if buttons.size()==1:
        var hint_button:Button=buttons[0]
        expect(hint_button.custom_minimum_size.y>=44.0,"Hint button is at least 44 pt tall")
        var start:Array=scene.state["entries"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["entries"]==start,"first press only shows where to look")
        expect(scene.status_label.text.begins_with("Look at"),"first press says where to look")
        hint_button.pressed.emit()
        var changed:int=0
        for i in range(start.size()):
            if scene.state["entries"][i]!=start[i]:
                changed+=1
        expect(changed==1,"second press turns exactly one pipe into place")
        expect(HintLog.used("0")==1,"the reveal is counted")
        scene._undo()
        expect(scene.state["entries"]==start,"Undo takes the hint back in one step")
        for i in range(60):
            if Rules.complete(scene.level,scene.state["entries"]):
                break
            hint_button.pressed.emit()
            hint_button.pressed.emit()
        expect(Rules.complete(scene.level,scene.state["entries"]),"pressing Hint can finish the board")
        expect(scene.status_label.text.contains("Solved with"),"the solve message notes hints used")
        expect(hint_button.disabled,"Hint is off once the board is solved")
    scene.queue_free()
    await process_frame
    _clean()
    print("hint checks=%d failures=%d"%[checks,failures])
    quit(1 if failures>0 else 0)
