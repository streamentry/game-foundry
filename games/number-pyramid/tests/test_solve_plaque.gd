extends SceneTree
## Solve plaque and one-tap Next: a solved board shows the "SET IN STONE" plaque above
## the pyramid and names the next board on the Next button. Undo, Restart and Next
## clear the plaque; reduced motion shows it with no tween running.
const Factory=preload("res://scripts/level_factory.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const Motion=preload("res://scripts/motion.gd")
const SETTINGS_FILE:="user://settings.json"
var checks:int=0
var failures:int=0
var app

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
    push_error("Solve plaque watchdog: UI playthrough did not exit; inspect preceding runtime error")
    quit(1)

func _remove(path:String)->void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

## Fills every empty bottom stone of the current board through the player controls.
func _solve_current(index:int)->void:
    var answer:Array=Factory.reference_solution(index)
    for i in range(answer.size()):
        if int(app.state["entries"][i])==0:
            app._select(i)
            app._enter(int(answer[i]))

func _run()->void:
    DailyBoard.clear_all()
    _remove(Progress.FILE_PATH)
    _remove(SETTINGS_FILE)
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        quit(1)
        return
    app=packed.instantiate()
    root.add_child(app)
    await process_frame
    expect(not app.plaque.visible,"plaque hidden before any solve")
    expect(app.next_button.text=="Next","Next reads plain before a solve")

    _solve_current(0)
    expect(app.plaque.visible,"plaque shows once board 1 is solved")
    expect(app.plaque_label.text.contains("SET IN STONE") and app.plaque_label.text.contains("Board 1"),
        "plaque names board 1: "+app.plaque_label.text)
    expect(app.plaque_label.get_theme_font_size("font_size")>=16,"plaque text is at least 16 px")
    var next_name:String=str(Factory.make(1)["name"])
    expect(app.next_button.text.begins_with("Next: ") and app.next_button.text.contains(next_name),
        "Next names board 2: "+app.next_button.text)
    expect(app.next_button.accessibility_name==app.next_button.text,"Next accessibility name matches its text")

    app._undo()
    expect(not app.plaque.visible,"Undo hides the plaque")
    expect(app.next_button.text=="Next","Undo reverts Next to plain text")

    _solve_current(0)
    expect(app.plaque.visible,"plaque returns after re-solving board 1")
    app._restart()
    expect(not app.plaque.visible,"Restart hides the plaque")
    expect(app.next_button.text=="Next","Restart reverts Next to plain text")

    _solve_current(0)
    expect(app.plaque.visible,"plaque returns before Next")
    app._next()
    await process_frame
    expect(app.state["level"]==1,"Next opens board 2")
    expect(not app.plaque.visible,"plaque hidden on unsolved board 2")

    # Let the earlier (normal-motion) plaque pop finish, so only reduced-motion tweens are checked.
    for frame in range(120):
        if Motion.running(app.plaque)==0:break
        await process_frame
    app.set_reduced_motion(true)
    _solve_current(1)
    expect(app.plaque.visible,"reduced motion still shows the plaque")
    expect(app.plaque_label.text.contains("Board 2"),"plaque names board 2 under reduced motion")
    expect(Motion.running(app.plaque)==0,"reduced motion runs no plaque tween")

    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    _remove(Progress.FILE_PATH)
    _remove(SETTINGS_FILE)
    print("Solve plaque: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
