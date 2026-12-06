extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const BestMoves=preload("res://scripts/best_moves.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(30.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("Solve stamp watchdog: scene test did not exit; inspect preceding runtime error")
    quit(1)

func _showing(stamp:Label)->bool:
    return stamp.is_visible_in_tree()

func _solve(app,path:Array)->void:
    for step in path:
        app._tap(int(step))

func _reset_saves()->void:
    BestMoves.clear()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

func _run()->void:
    _reset_saves()
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        quit(1)
        return
    var app=packed.instantiate()
    root.add_child(app)
    await process_frame
    var stamp:Label=app.stamp
    expect(stamp!=null,"the IN ORDER stamp exists")
    expect(not _showing(stamp),"the stamp is hidden at the start")
    var path:Array=Factory.reference_moves(0)

    app.motion.reduced_motion=true
    _solve(app,path)
    expect(_showing(stamp),"the stamp shows on a solved board")
    expect(stamp.scale==Vector2.ONE,"reduced motion leaves the stamp at scale 1")
    expect(is_equal_approx(stamp.rotation_degrees,-6.0),"the stamp rests at -6 degrees")
    expect(stamp.mouse_filter==Control.MOUSE_FILTER_IGNORE,"the stamp ignores the mouse")
    app._undo()
    expect(not _showing(stamp),"Undo hides the stamp")
    app._tap(int(path[path.size()-1]))
    expect(_showing(stamp),"the stamp shows again when the board is solved again")
    app._restart()
    expect(not _showing(stamp),"Restart hides the stamp")

    app.motion.reduced_motion=false
    _solve(app,path)
    expect(_showing(stamp),"the stamp shows on a solved board with motion on")
    expect(stamp.scale.is_equal_approx(Vector2(1.25,1.25)),"the stamp starts its entrance at 1.25 scale")
    await create_timer(0.4).timeout
    expect(stamp.scale==Vector2.ONE,"the stamp settles at exactly scale 1 after the entrance")
    expect(is_equal_approx(stamp.rotation_degrees,-6.0),"the stamp keeps -6 degrees after the entrance")

    app.queue_free()
    await process_frame
    _reset_saves()
    print("Solve stamp: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
