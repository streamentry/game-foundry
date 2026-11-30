extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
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
    expect(app.choices.get_child_count()>=1,"word choice cards appear")
    app._choose(int(answer[0]))
    expect(int(app.state["entries"][0])==int(answer[0]),"first word card changes one letter")
    app._undo()
    expect(app.state["entries"]==before,"Undo removes last word")
    # Every word card of the level is on screen, decoys included.
    expect(app.choices.get_child_count()==board["words"].size(),"every word card of the level is shown")
    var decoy:int=0
    for i in range(board["words"].size()):
        if not Rules.options(board,app.state["entries"]).has(i+1):
            decoy=i+1
            break
    expect(decoy>0,"board 1 shows a card that is not a legal next word")
    app.choice_buttons[decoy].pressed.emit()
    expect(app.state["entries"]==before,"a decoy card leaves the ladder unchanged")
    expect(app.status_label.text=="%s is not one letter from %s."%[str(board["words"][decoy-1]),str(board["start"])],
        "a decoy card says why it cannot move: "+app.status_label.text)
    app.choice_buttons[int(answer[0])].pressed.emit()
    expect(int(app.state["entries"][0])==int(answer[0]),"a legal card still makes the move")
    expect(app.choice_buttons[int(answer[0])].disabled,"a word already on the ladder is disabled")
    app._undo()
    app._restart()
    for step in answer:
        app._choose(int(step))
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
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Scene: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
