extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const BestMoves=preload("res://scripts/best_moves.gd")
const TEMP_PATH:String="user://test_best_moves.json"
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
    push_error("Best moves watchdog: scene test did not exit; inspect preceding runtime error")
    quit(1)

func _write_text(path:String,text:String)->void:
    var file:=FileAccess.open(path,FileAccess.WRITE)
    file.store_string(text)
    file.close()

func _solve(app,path:Array)->void:
    for step in path:
        app._tap(int(step))

func _run()->void:
    _check_file_rules()
    await _check_scene()
    BestMoves.clear(TEMP_PATH)
    BestMoves.clear()
    print("Best moves: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)

func _check_file_rules()->void:
    BestMoves.clear(TEMP_PATH)
    expect(BestMoves.load_all(TEMP_PATH)=={},"a missing file loads as an empty dictionary")
    expect(BestMoves.best("0",TEMP_PATH)==0,"no stored best reads as 0")
    var first:Dictionary=BestMoves.record("0",20,TEMP_PATH)
    expect(first["best"]==20 and first["improved"]==true,"first record stores 20 and reports an improvement")
    var worse:Dictionary=BestMoves.record("0",25,TEMP_PATH)
    expect(worse["best"]==20 and worse["improved"]==false,"a worse count keeps 20 without an improvement")
    var better:Dictionary=BestMoves.record("0",18,TEMP_PATH)
    expect(better["best"]==18 and better["improved"]==true,"a better count lowers the best to 18")
    var none:Dictionary=BestMoves.record("0",0,TEMP_PATH)
    expect(none["best"]==18 and none["improved"]==false,"a zero count reports the best without an improvement")
    expect(BestMoves.best("0",TEMP_PATH)==18,"a zero count does not change the stored best")
    _write_text(TEMP_PATH,"not json")
    expect(BestMoves.load_all(TEMP_PATH)=={},"a corrupt file loads as an empty dictionary")
    _write_text(TEMP_PATH,"{\"a\":3,\"b\":-1,\"c\":\"x\"}")
    expect(BestMoves.load_all(TEMP_PATH)=={"a":3},"only whole numbers of at least 1 with String keys are kept")
    BestMoves.clear(TEMP_PATH)
    expect(not FileAccess.file_exists(TEMP_PATH),"clear removes the test file")

func _check_scene()->void:
    BestMoves.clear()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    DailyBoard.clear_all()
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        return
    var app=packed.instantiate()
    root.add_child(app)
    await process_frame
    var path:Array=Factory.reference_moves(0)
    expect(path.size()==int(Factory.make(0)["minimum"]),"reference route for board 0 is a shortest route")
    _solve(app,path)
    expect(Rules.complete(app.level,app.state["entries"]),"board 0 solved through player taps")
    expect(app.status_label.text.contains("You found the shortest route."),"solve reports the shortest route")
    expect(BestMoves.best("0")==path.size(),"the stored best for board 0 is the solved slide count")
    app._undo()
    expect(app.route_note=="","Undo clears the route line")
    expect(not app.status_label.text.contains("shortest route"),"Undo removes the route line from the status")
    app.queue_free()
    await process_frame
    BestMoves.clear()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
