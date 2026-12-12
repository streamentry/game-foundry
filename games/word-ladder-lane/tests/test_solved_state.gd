extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const Main=preload("res://scripts/main.gd")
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
    push_error("Solved state test watchdog: UI playthrough did not exit; inspect preceding runtime error")
    quit(1)

func _clear_saves()->void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

func _tile_is_success(tile:Control)->bool:
    var shape:=tile.get_theme_stylebox("panel") as StyleBoxFlat
    return shape!=null and shape.border_color==Main.SUCCESS

func _any_success_tile(app)->bool:
    for row in app.ladder_rows:
        for tile in row:
            if _tile_is_success(tile):return true
    return false

func _check_unsolved(app,label:String)->void:
    expect(app.goal_caption.text=="GOAL","%s: goal caption reads GOAL"%label)
    expect(str(app.goal_tiles[0].get_parent().accessibility_name).begins_with("GOAL "),"%s: goal row is announced as GOAL"%label)
    expect(app.frame_style.border_color==Main.RAIL,"%s: frame border is RAIL"%label)
    expect(not _any_success_tile(app),"%s: no tile carries the SUCCESS border"%label)

func _check_solved(app,label:String)->void:
    expect(app.goal_caption.text=="REACHED","%s: goal caption reads REACHED"%label)
    expect(str(app.goal_tiles[0].get_parent().accessibility_name).begins_with("REACHED "),"%s: goal row is announced as REACHED"%label)
    expect(app.frame_style.border_color==Main.ACCENT,"%s: frame border is ACCENT"%label)
    var last:Array=app.ladder_rows[-1]
    expect(last.size()==4,"%s: final rung has four tiles"%label)
    for tile in last:
        var shape:=tile.get_theme_stylebox("panel") as StyleBoxFlat
        expect(shape!=null and shape.border_color==Main.SUCCESS,"%s: final rung tile has SUCCESS border"%label)
        expect(shape!=null and shape.border_width_left==3,"%s: final rung tile border is 3 px"%label)

func _play(app,answer:Array)->void:
    for step in answer:
        app._choose(int(step))

func _run()->void:
    _clear_saves()
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        quit(1)
        return
    var app=packed.instantiate()
    root.add_child(app)
    await process_frame
    var answer:Array=Factory.reference_solution(0)
    var level:Dictionary=Factory.make(0)

    _check_unsolved(app,"unsolved start")

    _play(app,answer)
    await process_frame
    expect(Rules.complete(level,app.state["entries"]),"first board solved through player controls")
    _check_solved(app,"solved")

    app._undo()
    await process_frame
    _check_unsolved(app,"after Undo")

    app._choose(int(answer[answer.size()-1]))
    await process_frame
    _check_solved(app,"solved again after Undo")

    app._restart()
    await process_frame
    _check_unsolved(app,"after Restart")

    app.motion.reduced_motion=true
    _play(app,answer)
    await process_frame
    expect(Rules.complete(level,app.state["entries"]),"reduced-motion board solved")
    _check_solved(app,"reduced motion solved")

    app.queue_free()
    await process_frame
    _clear_saves()
    print("Solved state: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
