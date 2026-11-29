extends SceneTree
## Sliding Tiles hints: on every level, hints alone finish the puzzle in exactly the
## stored shortest number of slides, each hint is a legal slide that stays on a
## shortest path, hints still finish from scrambled boards, and the real scene's
## Hint button nudges first, slides on the second press, and the slide can be undone.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Hints=preload("res://scripts/hints.gd")
const HintLog=preload("res://scripts/hint_log.gd")
const Progress=preload("res://scripts/progress.gd")
# Wall-clock guard against a pathological search, not a frame budget: the
# design target is 200 ms on a phone, but CI hosts under load run 2-3x slower,
# so the test fails only past 1,000 ms (slowest hint is printed every run).
const BUDGET_MS:int=1000
var checks:int=0
var failures:int=0
var slowest_ms:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(150.0)
    watchdog.timeout.connect(func()->void:
        push_error("hint test watchdog")
        quit(1))
    call_deferred("_run")

func _clean()->void:
    HintLog.clear_all()
    for suffix in ["",".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH+suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH+suffix))

## One hint press on a board, timed against the per-hint budget.
func _timed_hint(level:Dictionary,entries:Array)->Dictionary:
    var started:int=Time.get_ticks_msec()
    var hint:Dictionary=Hints.next_hint(level,entries,Rules.GOAL)
    slowest_ms=maxi(slowest_ms,Time.get_ticks_msec()-started)
    return hint

## Legal slides from the start board, always taking the first (or last) option
## that does not undo the previous slide. Gives a scrambled but reachable board.
func _scramble(entries:Array,count:int,use_last:bool)->Array:
    var current:Array=entries.duplicate()
    var came_from:int=-1
    for _step in range(count):
        var blank:int=current.find(0)
        var options:Array=[]
        for p in range(9):
            if Rules.adjacent(p,blank) and p!=came_from:
                options.append(p)
        var pick:int=int(options.back()) if use_last else int(options[0])
        came_from=blank
        current=Rules.moved(current,pick)
    return current

func _solve_by_hints(level:Dictionary,start:Array)->Dictionary:
    var entries:Array=start.duplicate()
    var steps:int=0
    var ok:bool=true
    while steps<=40:
        var hint:Dictionary=_timed_hint(level,entries)
        if hint["kind"]=="none":
            break
        var blank:int=entries.find(0)
        var cell:int=int(hint["cells"][0]) if hint["cells"].size()==1 else -1
        if hint["kind"]!="reveal" or cell<0 or not Rules.adjacent(cell,blank) \
                or not hint["area"].has(cell) or int(hint["to"])!=blank \
                or int(hint["value"])!=int(entries[cell]) \
                or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
            ok=false
            break
        var moved:Array=Rules.moved(entries,cell)
        # Each hinted slide must move the board one step closer to the goal.
        if moved.is_empty() or Hints.solve(moved,Rules.GOAL).size()!=Hints.solve(entries,Rules.GOAL).size()-1:
            ok=false
            break
        entries=moved
        steps+=1
    return {"ok":ok and Rules.complete(level,entries),"steps":steps}

func _run()->void:
    _clean()
    # Every level, from its start: hints alone solve it in the stored shortest count.
    for index in range(Factory.COUNT):
        var level:Dictionary=Factory.make(index)
        var start:Array=Rules.blank(level)
        var minimum:int=int(level["minimum"])
        expect(Hints.solve(start,Rules.GOAL).size()==minimum,
            "level %d: solver distance equals the stored minimum %d"%[index+1,minimum])
        var result:Dictionary=_solve_by_hints(level,start)
        expect(bool(result["ok"]),"level %d: hints alone solve it, one legal shortest slide each"%(index+1))
        expect(int(result["steps"])==minimum,
            "level %d: %d hinted slides for a %d-move solution"%[index+1,int(result["steps"]),minimum])
        # Two scrambled but reachable starting boards per level.
        for use_last in [false,true]:
            var scrambled:Array=_scramble(start,3,use_last)
            var from_scramble:int=Hints.solve(scrambled,Rules.GOAL).size()
            var again:Dictionary=_solve_by_hints(level,scrambled)
            expect(bool(again["ok"]) and int(again["steps"])==from_scramble,
                "level %d: hints finish from a scrambled board in its shortest count"%(index+1))
            expect(from_scramble>=minimum-3 and from_scramble<=minimum+3,
                "level %d: a board three slides away is within three of the minimum"%(index+1))
    expect(slowest_ms<BUDGET_MS,"every hint returns under %d ms (slowest %d ms)"%[BUDGET_MS,slowest_ms])
    # Solved board: nothing left to hint.
    var done:Dictionary=Factory.make(0)
    expect(Hints.next_hint(done,Rules.GOAL,Rules.GOAL)["kind"]=="none","a solved board has no hint")

    # Scene: nudge, slide, undo, solve note.
    var scene:Node=load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var button:Array=scene.find_children("*","Button",true,false).filter(
        func(b:Button)->bool: return b.text=="Hint")
    expect(button.size()==1,"one Hint button")
    if button.size()==1:
        var hint_button:Button=button[0]
        expect(hint_button.custom_minimum_size.y>=44.0,"Hint button is at least 44 pt tall")
        var start:Array=scene.state["entries"].duplicate()
        var expected_cell:int=int(Hints.next_hint(scene.level,start,Rules.GOAL)["cells"][0])
        hint_button.pressed.emit()
        expect(scene.state["entries"]==start,"first press only shows which tile to slide")
        expect(scene.status_label.text.begins_with("Slide"),"first press explains the next slide")
        hint_button.pressed.emit()
        var changed:int=0
        for i in range(start.size()):
            if scene.state["entries"][i]!=start[i]:
                changed+=1
        expect(changed==2,"second press makes exactly one slide (two squares change)")
        expect(scene.state["entries"]==Rules.moved(start,expected_cell),"the slide is the hinted tile")
        expect(HintLog.used("0")==1,"the slide is counted as a hint")
        scene._undo()
        expect(scene.state["entries"]==start,"Undo takes the hinted slide back")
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
    print("Sliding Tiles hints: %d checks, %d failures, slowest hint %d ms"%[checks,failures,slowest_ms])
    quit(1 if failures>0 else 0)
