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
    push_error("Scene test watchdog: UI playthrough did not exit; inspect preceding runtime error")
    quit(1)

func _run()->void:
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
    expect(app.state["level"]==0,"first level opens offline")
    expect(app.next_button.disabled,"next level stays locked before solve")
    var board:Dictionary=app.level
    var answer:Array=Factory.reference_solution(0)
    var before:Array=app.state["entries"].duplicate()
    var visible_cards:int=0
    for card in app.choice_buttons:
        if card.visible:visible_cards+=1
    expect(visible_cards==3,"three word card choices appear on a 3x3 level")
    app._choose(int(answer[0]))
    expect(int(app.state["entries"][0])==int(answer[0]),"first square row chosen")
    app._undo()
    expect(app.state["entries"]==before,"Undo removes selected row")
    app._restart()
    for word_id in answer:
        app._choose(int(word_id))
    expect(Rules.complete(app.level,app.state["entries"]),
        "first board solved through actual player controls")
    expect(not app.next_button.disabled,"correct solution unlocks next")
    expect(FileAccess.file_exists(Progress.FILE_PATH),"successful input saved locally")
    app._next()
    await process_frame
    expect(app.state["level"]==1,"second original puzzle loads")
    app._previous()
    await process_frame
    expect(app.state["level"]==0,"Previous returns to first level")
    var spare_index:int=-1
    for index in range(Factory.COUNT):
        var candidate:Dictionary=Factory.make(index)
        if int(candidate["size"])==4 and candidate["words"].size()>4:
            spare_index=index
            break
    expect(spare_index>=0,"a 4x4 level with a spare card exists")
    Progress.set_level(app.state,spare_index)
    app._load_level(0)
    await process_frame
    var big:Dictionary=app.level
    var shown:int=big["words"].size()
    expect(int(big["size"])==4 and shown>4,"first 4x4 level with a spare card is 4x4 with spare cards")
    expect(app.choice_buttons.filter(func(c): return c.visible).size()==shown,"every card of the 4x4 level appears")
    for word_id in Factory.reference_solution(spare_index):
        app._choose(int(word_id))
    expect(Rules.complete(big,app.state["entries"]),"4x4 level solved through player controls, spare card unused")
    app._restart()
    expect(app.state["entries"]==Rules.blank(big),"Restart clears a 4x4 board")
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Scene: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
