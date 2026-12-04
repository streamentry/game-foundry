extends SceneTree
const TapMode=preload("res://scripts/tap_mode.gd")
const Progress=preload("res://scripts/progress.gd")
const Milestones=preload("res://scripts/milestones.gd")
const SETTINGS_PATH:String="user://settings.json"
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
    push_error("Tap mode test watchdog: UI playthrough did not exit; inspect preceding runtime error")
    quit(1)

func _remove(path:String)->void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _clean()->void:
    _remove(Progress.FILE_PATH)
    _remove(SETTINGS_PATH)
    _remove(Milestones.PATH)

func _write_settings(text:String)->void:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    file.store_string(text)
    file.close()

func _check_pure()->void:
    var table:Array=[
        [TapMode.CYCLE,0,1],[TapMode.CYCLE,1,2],[TapMode.CYCLE,2,0],
        [TapMode.FILL,0,1],[TapMode.FILL,1,0],[TapMode.FILL,2,1],
        [TapMode.CROSS,0,2],[TapMode.CROSS,1,2],[TapMode.CROSS,2,0]]
    for row in table:
        var got:int=TapMode.next_value(int(row[0]),int(row[1]))
        expect(got==int(row[2]),"next_value(mode %d, value %d) is %d, got %d"%[row[0],row[1],row[2],got])
    expect(TapMode.next_mode(TapMode.CYCLE)==TapMode.FILL,"mode cycles Cycle to Fill")
    expect(TapMode.next_mode(TapMode.FILL)==TapMode.CROSS,"mode cycles Fill to Cross")
    expect(TapMode.next_mode(TapMode.CROSS)==TapMode.CYCLE,"mode cycles Cross back to Cycle")
    expect(TapMode.valid("x")==TapMode.CYCLE,"valid: text falls back to Cycle")
    expect(TapMode.valid(5)==TapMode.CYCLE,"valid: 5 falls back to Cycle")
    expect(TapMode.valid(-1)==TapMode.CYCLE,"valid: -1 falls back to Cycle")
    expect(TapMode.valid(1.5)==TapMode.CYCLE,"valid: 1.5 falls back to Cycle")
    expect(TapMode.valid(2)==TapMode.CROSS,"valid: 2 is Cross")
    expect(TapMode.valid(1.0)==TapMode.FILL,"valid: whole float 1.0 is Fill")
    expect(TapMode.label(TapMode.CYCLE)!=TapMode.label(TapMode.FILL) and TapMode.label(TapMode.FILL)!=TapMode.label(TapMode.CROSS),"each mode has its own label")

func _check_scene()->void:
    _clean()
    var packed:PackedScene=load("res://scenes/main.tscn")
    var app=packed.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.tap_mode==TapMode.CYCLE,"fresh install starts in Cycle mode")
    expect(app.tap_mode_button.custom_minimum_size.y>=48.0,"mode button is at least 48 px tall")
    app.tap_mode_button.pressed.emit()
    expect(app.tap_mode==TapMode.FILL,"pressing the mode button moves to Fill")
    expect(app.tap_mode_button.text==TapMode.label(TapMode.FILL),"mode button shows Fill label")
    expect(app.tap_mode_button.accessibility_name==app.tap_mode_button.text,"mode button accessibility name matches its text")
    app._tap(0)
    expect(int(app.state["entries"][0])==1,"Fill: tap fills a square")
    app._tap(0)
    expect(int(app.state["entries"][0])==0,"Fill: second tap clears the square")
    app.tap_mode_button.pressed.emit()
    expect(app.tap_mode==TapMode.CROSS,"pressing again moves to Cross")
    var before:Array=app.state["entries"].duplicate()
    app._tap(0)
    expect(int(app.state["entries"][0])==2,"Cross: tap crosses a square")
    app._undo()
    expect(app.state["entries"]==before,"Undo restores the exact marks before the cross")
    app.queue_free()
    await process_frame

    # Old settings file: reduced motion only. It loads as reduced motion on and Cycle mode.
    _write_settings("{\"reduced_motion\":true}")
    app=packed.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.tap_mode==TapMode.CYCLE,"old settings file loads in Cycle mode")
    expect(app.motion.reduced_motion,"old settings file keeps reduced motion on")
    app.tap_mode_button.pressed.emit()
    expect(app.tap_mode==TapMode.FILL,"mode set to Fill before restart")
    app.queue_free()
    await process_frame

    # A new instance reads the saved mode and keeps reduced motion.
    app=packed.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.tap_mode==TapMode.FILL,"saved tap mode is read back on a new launch")
    expect(app.motion.reduced_motion,"saved settings keep reduced motion after a mode change")
    app.queue_free()
    await process_frame

func _run()->void:
    _check_pure()
    await _check_scene()
    _clean()
    print("Tap mode: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
