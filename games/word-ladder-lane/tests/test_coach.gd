extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const SETTINGS:String="user://settings.json"
const FIRST:String="First step: tap a word card"
const CHANGED:String="Good. Keep climbing, one letter per step"
const STUCK:String="Stuck? Undo steps back"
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
    push_error("Coach test watchdog: UI playthrough did not exit; inspect preceding runtime error")
    quit(1)

func _remove(path:String)->void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _clear_saves()->void:
    DailyBoard.clear_all()
    _remove(Progress.FILE_PATH)
    _remove(SETTINGS)

func _settings()->Dictionary:
    if not FileAccess.file_exists(SETTINGS):return {}
    var file:=FileAccess.open(SETTINGS,FileAccess.READ)
    if file==null:return {}
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return {}
    if typeof(parser.data)!=TYPE_DICTIONARY:return {}
    return parser.data

func _open_app(packed:PackedScene)->Node:
    var app=packed.instantiate()
    root.add_child(app)
    return app

func _run()->void:
    _clear_saves()
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        quit(1)
        return
    var app=_open_app(packed)
    await process_frame
    expect(app.state["level"]==0,"fresh launch opens board 1")
    expect(app.guidance.text.contains(FIRST),"fresh launch shows the first-step coach")
    var answer:Array=Factory.reference_solution(0)
    app._choose(int(answer[0]))
    expect(app.guidance.text.contains(CHANGED),"first placed card shows the changed-letter coach")
    app._undo()
    expect(app.guidance.text.contains(STUCK),"undo in step 1 shows the stuck coach")
    app._restart()
    for step in answer:
        app._choose(int(step))
    expect(Rules.complete(app.level,app.state["entries"]),"board 1 solved through player controls")
    expect(not app.guidance.text.contains(STUCK) and not app.guidance.text.contains("Keep climbing"),
        "solved board 1 shows no coach line")
    expect(app.coach_done,"solving board 1 finishes the coach")
    expect(_settings().get("coach_done",false)==true,"coach_done is saved to settings")
    app.queue_free()
    await process_frame

    app=_open_app(packed)
    await process_frame
    app._restart()
    expect(app.coach_done,"coach stays finished after reopening")
    expect(not app.guidance.text.contains(FIRST) and not app.guidance.text.contains(STUCK),
        "reopened board 1 shows no coach line even after Restart")
    app.queue_free()
    await process_frame

    _remove(Progress.FILE_PATH)
    _remove(SETTINGS)
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://"))
    var file:=FileAccess.open(SETTINGS,FileAccess.WRITE)
    file.store_string(JSON.stringify({"reduced_motion":true}))
    file.close()
    app=_open_app(packed)
    await process_frame
    expect(app.guidance.text.contains(FIRST),"old settings format (no coach_done) still shows the coach")
    expect(app.motion.reduced_motion,"old settings format keeps reduced motion on")
    app.queue_free()
    await process_frame

    _remove(Progress.FILE_PATH)
    _remove(SETTINGS)
    file=FileAccess.open(SETTINGS,FileAccess.WRITE)
    file.store_string(JSON.stringify({"coach_done":true}))
    file.close()
    app=_open_app(packed)
    await process_frame
    expect(not app.guidance.text.contains(FIRST),"settings with coach_done hides the coach")
    app.queue_free()
    await process_frame

    _remove(Progress.FILE_PATH)
    _remove(SETTINGS)
    app=_open_app(packed)
    await process_frame
    app._enter_daily()
    await process_frame
    expect(not app.guidance.text.contains(FIRST) and not app.guidance.text.contains(STUCK),
        "daily board shows no coach line")
    app.queue_free()
    await process_frame

    _clear_saves()
    print("Coach: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
