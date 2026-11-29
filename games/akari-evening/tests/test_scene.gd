extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(18.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("Scene test watchdog: UI playthrough did not exit; inspect preceding runtime error")
    quit(1)

func _run()->void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        quit(1)
        return
    var app=packed.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.state["level"]==0,"first level opens offline")
    expect(app.next_button.disabled,"next level stays locked before solve")
    var board:Dictionary=app.level
    var answer:Array=Factory.reference_solution(0)
    var before:Array=app.state["entries"].duplicate()
    expect(app.cells.size()==16 and app.cells[0].custom_minimum_size.x>=48,
        "large original Akari wall and lamp board")
    var first:int=-1
    for i in range(answer.size()):
        if int(answer[i])==1:
            first=i
            break
    expect(first>=0,"test contains an original lamp")
    app._tap(first)
    expect(int(app.state["entries"][first])==1,"tap places lamp")
    app._undo()
    expect(app.state["entries"]==before,"Undo removes lamp and preserves walls")
    app._restart()
    for i in range(answer.size()):
        if int(answer[i])!=3:
            for k in range(int(answer[i])):
                app._tap(i)
    expect(Rules.complete(app.level,app.state["entries"]),
        "first board solved through actual player controls")
    expect(not app.next_button.disabled,"correct solution unlocks next")
    expect(app.next_button.text=="Next puzzle","solved board names the next step")
    var solved_entries:Array=app.state["entries"].duplicate()
    app._restart()
    expect(app.state["entries"]==Rules.blank(app.level),"Restart clears the board")
    app._undo()
    expect(app.state["entries"]==solved_entries,"Undo reverts Restart")
    expect(FileAccess.file_exists(Progress.FILE_PATH),"successful input saved locally")
    app._next()
    await process_frame
    expect(app.state["level"]==1,"second original puzzle loads")
    expect(app.next_button.text=="Next","unsolved board keeps the plain Next label")
    app.motion.reduced_motion=true
    var rng:=RandomNumberGenerator.new()
    rng.seed=20261130
    var walls_now:Dictionary=Rules.wall_map(app.level)
    var open_cells:Array=[]
    for i in range(app.cells.size()):
        if not walls_now.has(i):open_cells.append(i)
    var undo_failures:int=0
    for step in range(1000):
        var prior:Array=app.state["entries"].duplicate()
        app._tap(open_cells[rng.randi_range(0,open_cells.size()-1)])
        if app.state["entries"]!=prior:
            app._undo()
            if app.state["entries"]!=prior:undo_failures+=1
    expect(undo_failures==0,"1000 random taps each undo back to the exact prior state")
    app._show_hint()
    expect(not app.hint_text.is_empty(),"Hint explains a deduction or says none is visible")
    app._tap(open_cells[0])
    expect(app.hint_text.is_empty() and app.hint_cell==-1,"any move clears the hint")
    app.motion.reduced_motion=false
    app._previous()
    await process_frame
    expect(app.state["level"]==0,"Previous returns to first level")
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Scene: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
