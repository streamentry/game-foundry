extends SceneTree
## A solved picture is shown clean: crossed squares go blank, filled squares stay,
## and the status names the picture. Undo brings the crosses back.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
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
    push_error("Reveal test watchdog: UI playthrough did not exit; inspect preceding runtime error")
    quit(1)

func _remove(path:String)->void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _clean()->void:
    _remove(Progress.FILE_PATH)
    _remove(SETTINGS_PATH)
    _remove(Milestones.PATH)

## Plays the reference solution through the real write path. Returns the texts shown afterwards.
func _solve(app)->Array:
    var answer:Array=Factory.reference_solution(0)
    for i in range(answer.size()):
        app._set_entry(i,int(answer[i]))
    var texts:Array=[]
    for item in app.cells:
        texts.append(str(item.text))
    return texts

func _check_board(app,texts:Array,label:String)->void:
    var answer:Array=Factory.reference_solution(0)
    expect(Rules.complete(app.level,app.state["entries"]),"%s: board is solved"%label)
    for i in range(answer.size()):
        if int(answer[i])==2:
            expect(texts[i]=="","%s: crossed square %d shows no mark"%[label,i])
        elif int(answer[i])==1:
            expect(texts[i]=="■","%s: filled square %d shows the filled mark"%[label,i])
    var name:String=str(app.level["name"])
    expect(app.status_label.text.contains(name),"%s: status names the picture %s"%[label,name])
    expect(app.status_label.text.contains("Picture revealed"),"%s: status says the picture is revealed"%label)

func _run()->void:
    _clean()
    var packed:PackedScene=load("res://scenes/main.tscn")
    var app=packed.instantiate()
    root.add_child(app)
    await process_frame

    var texts:Array=_solve(app)
    _check_board(app,texts,"motion on")

    app._undo()
    var crosses:int=0
    for item in app.cells:
        if str(item.text)=="×":crosses+=1
    expect(crosses>0,"after Undo a cross shows again")
    expect(not Rules.complete(app.level,app.state["entries"]),"after Undo the board is not solved")

    # Same final picture with reduced motion on, on a restarted board.
    app._set_reduced_motion(true)
    app._restart()
    var quiet_texts:Array=_solve(app)
    _check_board(app,quiet_texts,"reduced motion")
    expect(quiet_texts==texts,"reduced motion shows the same final texts")

    app.queue_free()
    await process_frame
    _clean()
    print("Reveal: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
