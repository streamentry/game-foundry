extends SceneTree
## The garden bed in the real scene: shown on journey boards, hidden on Today's board,
## one more flower after a solve, and the grow tween ends at rest (QA A6, P2, F3, F4).
const Factory=preload("res://scripts/level_factory.gd")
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
    var watchdog:SceneTreeTimer=create_timer(20.0)
    watchdog.timeout.connect(func()->void:
        push_error("FAIL: garden scene watchdog")
        quit(1))
    call_deferred("_run")

func _clear()->void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

func _run()->void:
    _clear()
    var app=load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    app.motion.reduced_motion=false   # a saved setting from another test must not decide this one
    await process_frame
    expect(app.garden.visible,"garden bed shows on a journey board")
    expect(str(app.garden.accessibility_name).contains("0 of 10 in bloom"),"fresh garden has no flowers: %s"%app.garden.accessibility_name)
    expect(app.garden.running()==0,"no grow on first build")
    var answer:Array=Factory.reference_solution(0)
    for i in range(answer.size()):
        app._set_entry(i,int(answer[i]))
    expect(str(app.garden.accessibility_name).contains("1 of 10 in bloom"),"solve adds a flower: %s"%app.garden.accessibility_name)
    expect(app.garden.running()==1,"the new flower grows")
    await create_timer(0.8).timeout
    expect(app.garden.running()==0 and app.garden._grow.is_empty(),"grow ends at rest")
    app._next()
    await process_frame
    expect(str(app.garden.accessibility_name).contains("1 of 10 in bloom"),"next board keeps the flower")
    expect(app.garden.running()==0,"moving to the next board grows nothing")
    app._undo()
    app._restart()
    app.motion.reduced_motion=true
    app._previous()
    for i in range(answer.size()):
        app._set_entry(i,0)
    for i in range(answer.size()):
        app._set_entry(i,int(answer[i]))
    expect(app.garden.running()==0,"reduced motion: no grow tween")
    app._toggle_daily()
    await process_frame
    expect(not app.garden.visible,"garden bed hidden on Today's board")
    app._toggle_daily()
    await process_frame
    expect(app.garden.visible,"garden bed back after leaving Today's board")
    app.queue_free()
    _clear()
    print("GardenScene: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
