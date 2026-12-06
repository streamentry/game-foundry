extends SceneTree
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
    push_error("Move count watchdog: scene test did not exit; inspect preceding runtime error")
    quit(1)

func _first_neighbour(blank:int)->int:
    for p in range(9):
        if Rules.adjacent(p,blank):return p
    return -1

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
    # Slide back and forth between two cells: each step taps the tile that just moved.
    var previous:int=-1
    for n in range(70):
        var blank:int=app.state["entries"].find(0)
        var target:int=previous
        if not Rules.adjacent(target,blank):
            target=_first_neighbour(blank)
        previous=blank
        app._tap(target)
    expect(app.moves==70,"70 legal slides count as 70 moves beyond the history cap")
    expect(app.progress_label.text.begins_with("70 moves recorded"),"label shows 70 moves recorded")
    var blank_now:int=app.state["entries"].find(0)
    var far:int=-1
    for p in range(9):
        if p!=blank_now and not Rules.adjacent(p,blank_now):
            far=p
            break
    app._tap(far)
    expect(app.moves==70,"a refused non-adjacent tap does not change the move count")
    app._undo()
    expect(app.moves==69,"Undo lowers the move count to 69")
    expect(app.progress_label.text.begins_with("69 moves recorded"),"label shows 69 moves recorded after Undo")
    app._restart()
    expect(app.moves==0,"Restart resets the move count to 0")
    expect(app.progress_label.text.begins_with("0 moves recorded"),"label shows 0 moves recorded after Restart")
    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Move count: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
