extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const Display=preload("res://scripts/display.gd")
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
    push_error("Column alignment test watchdog: UI check did not exit; inspect preceding runtime error")
    quit(1)

func _clear_saves()->void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

func _settle()->void:
    for i in range(2):
        await process_frame

## Empty string when every tile column starts at the same x as the goal row.
func _columns_problem(app)->String:
    for r in range(app.ladder_rows.size()):
        for i in range(4):
            var x:float=app.ladder_rows[r][i].global_position.x
            var goal_x:float=app.goal_tiles[i].global_position.x
            if absf(x-goal_x)>1.0:
                return "row %d column %d at x=%.1f, goal at x=%.1f"%[r,i,x,goal_x]
    return ""

## Empty string when every caption label shows its whole text.
func _captions_problem(app)->String:
    for row in app.shown_words.get_children():
        var tag:Label=row.get_child(0).get_child(0) as Label
        if tag==null:
            return "row without a caption label"
        if tag.get_minimum_size().x>tag.size.x+0.5:
            return "caption '%s' needs %.1f px, has %.1f px"%[tag.text,tag.get_minimum_size().x,tag.size.x]
    return ""

func _check(app,label:String)->void:
    var columns:String=_columns_problem(app)
    expect(columns=="","%s: tile columns line up (%s)"%[label,columns])
    var captions:String=_captions_problem(app)
    expect(captions=="","%s: captions fully visible (%s)"%[label,captions])

func _run()->void:
    _clear_saves()
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        quit(1)
        return
    var app=packed.instantiate()
    root.add_child(app)
    await _settle()
    for size in [Vector2i(414,896),Vector2i(375,667)]:
        root.size=size
        await _settle()
        _check(app,"%dx%d start" % [size.x,size.y])
        app._choose(int(Factory.reference_solution(0)[0]))
        await _settle()
        _check(app,"%dx%d after one card" % [size.x,size.y])
    Display.set_large_text(true)
    await _settle()
    _check(app,"Larger text on, existing rows")
    app._restart()
    await _settle()
    _check(app,"Larger text on, rebuilt rows")
    app._choose(int(Factory.reference_solution(0)[0]))
    await _settle()
    _check(app,"Larger text on, after one card")
    Display.set_large_text(false)
    await _settle()
    if FileAccess.file_exists(Display.PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Display.PATH))
    app.queue_free()
    await process_frame
    _clear_saves()
    print("Column align: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
