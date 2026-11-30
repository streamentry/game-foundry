extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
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
    DailyBoard.clear_all()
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
    var side:int=int(app.level["size"])
    expect(app.cells.size()==side*side and app.cells[0].custom_minimum_size.x>=48,
        "pipe board has large rotatable tiles for its size")
    app._tap(0)
    expect(int(app.state["entries"][0])!=int(before[0]),"tap rotates a port direction")
    app._undo()
    expect(app.state["entries"]==before,"Undo restores pipe orientation")
    app._restart()
    for i in range(answer.size()):
        var turns:int=0
        while int(app.state["entries"][i])!=int(answer[i]) and turns<5:
            app._tap(i)
            turns+=1
        expect(int(app.state["entries"][i])==int(answer[i]),"all pipe ports reachable by rotation")
    expect(Rules.complete(app.level,app.state["entries"]),
        "first board solved through actual player controls")
    expect(not app.next_button.disabled,"correct solution unlocks next")
    expect(FileAccess.file_exists(Progress.FILE_PATH),"successful input saved locally")
    app._next()
    await process_frame
    expect(app.state["level"]==1,"second original puzzle loads")
    app._previous()
    await process_frame
    expect(app.state["level"]==0,"Previous returns to first level")
    Progress.set_level(app.state,30)
    app._load_level()
    await process_frame
    expect(app.cells.size()==25,"5x5 level loads 25 tiles")
    expect(app.cells[0].custom_minimum_size.x>=44 and app.cells[0].custom_minimum_size.y>=44,
        "5x5 tiles stay at least 44 px")
    Progress.set_level(app.state,0)
    app._load_level()
    await process_frame
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Scene: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
