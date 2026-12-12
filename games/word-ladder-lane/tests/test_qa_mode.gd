extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const Daily=preload("res://scripts/daily.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const HintLog=preload("res://scripts/hint_log.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(90.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("QA mode test watchdog: a capture mode did not finish; inspect preceding runtime error")
    quit(1)

func _run()->void:
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        quit(1)
        return
    for mode in ["mid","hint","solved","daily","settings"]:
        await _check_mode(packed,mode)
    _clean_saves()
    print("QA mode: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)

func _clean_saves()->void:
    DailyBoard.clear_all()
    HintLog.clear_all()
    for path in [Progress.FILE_PATH,"user://settings.json"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _check_mode(packed:PackedScene,mode:String)->void:
    _clean_saves()
    var app=packed.instantiate()
    root.add_child(app)
    await process_frame
    app.qa_mode(mode)
    for i in 8: await process_frame
    expect(app.motion.reduced_motion,"%s: motion is reduced for resting captures"%mode)
    if mode=="mid":
        var placed:int=0
        for value in app.state["entries"]:
            if int(value)>0:placed+=1
        expect(int(app.state["level"])==0 and placed==1,"mid: one card placed on level 0")
    elif mode=="hint":
        expect(int(app.state["level"])==7,"hint: journey board 8 is open")
        expect(str(app.status_label.text)!="","hint: nudge text is shown")
    elif mode=="solved":
        expect(Rules.complete(app.level,app.state["entries"]),"solved: reference solution completes board 1")
    elif mode=="daily":
        expect(app._in_daily(),"daily: today's board is open")
    elif mode=="settings":
        expect(app.reduce_toggle.button_pressed,"settings: reduce motion switch shows on")
    app.queue_free()
    await process_frame
    await process_frame
