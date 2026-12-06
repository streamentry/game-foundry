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
    push_error("Tiles home watchdog: scene test did not exit; inspect preceding runtime error")
    quit(1)

func _homed_cells(app)->int:
    var count:int=0
    for cell in app.cells:
        if str(cell.accessibility_name).contains("home"):count+=1
    return count

func _run()->void:
    expect(Rules.home_slots(Rules.GOAL)==[0,1,2,3,4,5,6,7],"solved board lists slots 0 through 7")
    expect(Rules.tiles_home(Rules.GOAL)==8,"solved board has eight tiles home")
    expect(Rules.tiles_home([8,7,6,5,4,3,2,1,0])==0,"fully reversed board has no tiles home")
    expect(Rules.tiles_home([1,2,3,4,5,6,0,7,8])==6,"fixture with two displaced tiles has six home")
    expect(Rules.home_slots([1,2,3,4,5,6,0,7,8])==[0,1,2,3,4,5],"home slots are the matching indexes in order")
    expect(not Rules.home_slots([0,2,3,4,5,6,7,8,1]).has(0),"blank is never counted as home")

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
    expect(app.progress_label.text.contains("Tiles home:"),"progress line shows tiles home")
    var path:Array=Factory.reference_moves(0)
    app._tap(int(path[0]))
    expect(_homed_cells(app)==Rules.tiles_home(app.state["entries"]),
        "cells named home match the tiles-home count after one slide")
    for step in path:
        app._tap(int(step))
    expect(Rules.complete(app.level,app.state["entries"]),"board 0 solved through player taps")
    expect(_homed_cells(app)==8,"every cell is named home on the solved board")
    expect(app.progress_label.text.contains("Tiles home: 8 of 8"),"progress line reads Tiles home: 8 of 8")
    var marked:StyleBox=app.cells[0].get_theme_stylebox("normal")
    expect(marked is StyleBoxFlat and (marked as StyleBoxFlat).border_width_bottom==4,
        "home tile gets the 4 px engraved underline")
    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Tiles home: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
