extends SceneTree
## First-board coach (idea 3): three steps that advance only on real player actions,
## hidden after solve or Skip tips, saved as coach_done next to reduced_motion, and
## compatible with settings files written before the coach existed.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const Coach=preload("res://scripts/coach.gd")
const SETTINGS_PATH:String="user://settings.json"
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(60.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("Coach test watchdog: scene playthrough did not exit; inspect preceding runtime error")
    quit(1)

func _unit()->void:
    var c=Coach.new()
    expect(c.text().begins_with("Step 1 of 3: "),"coach starts at step 1")
    var typed=Coach.new()
    expect(typed.advance("enter") and typed.text().begins_with("Step 3 of 3: "),"a number typed at once also moves on: a stone is chosen from the start")
    expect(not typed.advance("select") and typed.step==2,"an event of an earlier step is ignored")
    expect(c.advance("select"),"select advances step 1 to 2")
    expect(c.step==1 and c.text().begins_with("Step 2 of 3: "),"step 2 text shows")
    expect(not c.advance("select"),"second select at step 2 is ignored")
    expect(c.advance("enter"),"enter advances step 2 to 3")
    expect(c.text().begins_with("Step 3 of 3: "),"step 3 text shows")
    expect(c.advance("solve") and c.done,"solve finishes the coach")
    expect(c.text()=="","text is empty once done")
    expect(not c.advance("solve"),"events after done change nothing")
    var solved_early=Coach.new()
    expect(solved_early.advance("solve") and solved_early.done,"solve finishes at any step")
    var skipped=Coach.new()
    skipped.skip()
    expect(skipped.done and skipped.text()=="","skip finishes the coach")

func _clear_files()->void:
    for path in [SETTINGS_PATH,Progress.FILE_PATH,Progress.FILE_PATH+".tmp"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    DailyBoard.clear_all()

func _load_app()->Node:
    var packed:PackedScene=load("res://scenes/main.tscn")
    var app:Node=packed.instantiate()
    root.add_child(app)
    return app

func _settings()->Dictionary:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return {}
    var data:Variant=JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(data)!=TYPE_DICTIONARY:return {}
    return data

func _scene()->void:
    _clear_files()
    var app=_load_app()
    await process_frame
    expect(app.coach_label.is_visible_in_tree(),"coach shows on a fresh first board")
    expect(app.coach_label.text.begins_with("Step 1 of 3"),"coach starts at step 1 in the scene")
    var answer:Array=Factory.reference_solution(0)
    var first:int=app.state["entries"].find(0)
    app._select(first)
    expect(app.coach_label.text.begins_with("Step 2 of 3"),"selecting a bottom stone reaches step 2")
    app._enter(int(answer[first]))
    expect(app.coach_label.text.begins_with("Step 3 of 3"),"entering a digit reaches step 3")
    for i in range(4):
        if int(app.state["entries"][i])==0:
            app._select(i)
            app._enter(int(answer[i]))
    expect(Rules.complete(app.level,app.state["entries"]),"first board solved through player controls")
    expect(not app.coach_label.is_visible_in_tree(),"coach hides after the solve")
    var saved:Dictionary=_settings()
    expect(saved.get("coach_done",false)==true,"settings.json records coach_done true")
    expect(saved.has("reduced_motion"),"settings.json keeps reduced_motion")
    app.queue_free()
    await process_frame
    app=_load_app()
    await process_frame
    expect(not app.coach_label.is_visible_in_tree(),"second launch shows no coach")
    app.queue_free()
    await process_frame

func _skip_flow()->void:
    _clear_files()
    var app=_load_app()
    await process_frame
    app.coach_skip.pressed.emit()
    expect(not app.coach_label.is_visible_in_tree(),"Skip tips hides the coach")
    expect(_settings().get("coach_done",false)==true,"Skip tips saves coach_done")
    app.queue_free()
    await process_frame

func _old_settings()->void:
    _clear_files()
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    file.store_string(JSON.stringify({"reduced_motion":true}))
    file.close()
    var app=_load_app()
    await process_frame
    expect(app.motion.reduced_motion,"old settings file keeps reduced motion on")
    expect(app.coach_label.is_visible_in_tree(),"old settings file still shows the coach")
    app.queue_free()
    await process_frame

func _run()->void:
    _unit()
    await _scene()
    await _skip_flow()
    await _old_settings()
    _clear_files()
    print("Coach: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
