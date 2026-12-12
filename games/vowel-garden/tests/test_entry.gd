extends SceneTree
## Flowing entry: pure cursor rules, then keyboard and advance behaviour on the real scene.
const Entry=preload("res://scripts/entry.gd")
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
    var watchdog:SceneTreeTimer=create_timer(60.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("Entry test watchdog: did not exit; inspect preceding runtime error")
    quit(1)

func _key(code:Key,ctrl:bool=false)->InputEventKey:
    var ev:=InputEventKey.new()
    ev.keycode=code
    ev.pressed=true
    ev.ctrl_pressed=ctrl
    return ev

func _pure_checks()->void:
    expect(Entry.next_empty([1,0,0,1],0)==1,"next empty finds the slot after the cursor")
    expect(Entry.next_empty([1,0,1,1],2)==1,"next empty wraps to the start")
    expect(Entry.next_empty([0,1,1,1],3)==0,"next empty wraps from the end")
    expect(Entry.next_empty([1,1,1],1)==1,"no empty slot returns the cursor")
    expect(Entry.next_empty([1,0,1],1)==1,"only empty slot is the cursor itself")
    expect(Entry.next_empty([],0)==0,"empty list returns the cursor")
    expect(Entry.step(4,0,-1)==0,"step clamps at the first slot")
    expect(Entry.step(4,3,1)==3,"step clamps at the last slot")
    expect(Entry.step(4,1,1)==2,"step moves right")
    expect(Entry.step(4,2,-1)==1,"step moves left")
    expect(Entry.step(0,0,1)==0,"step on an empty board stays at zero")

func _run()->void:
    _pure_checks()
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
    expect(app.cells.size()>2,"first board has at least three vowel slots")
    if app.cells.size()<=2:
        quit(1)
        return
    app._select(0)
    app._enter(1)
    expect(int(app.state["entries"][0])==1,"vowel fills the selected slot")
    expect(app.selected==1,"successful entry advances to the next empty slot")
    expect(app.cells[1].accessibility_name.contains("selected"),"new selection is announced")
    app._enter(0)
    expect(app.selected==1,"erase on an empty slot does not move the selection")
    app._select(0)
    app._enter(9)
    expect(int(app.state["entries"][0])==1,"rejected value leaves the slot unchanged")
    expect(app.selected==0,"rejected entry does not move the selection")

    app._select(1)
    app._unhandled_key_input(_key(KEY_E))
    expect(int(app.state["entries"][1])==2,"E key fills the selected slot")
    expect(app.selected==Entry.next_empty(app.state["entries"],1),"E key advances like a tap")
    app._select(1)
    app._unhandled_key_input(_key(KEY_BACKSPACE))
    expect(int(app.state["entries"][1])==0,"Backspace erases the selected slot")
    expect(app.selected==1,"erase does not move the selection")
    app._unhandled_key_input(_key(KEY_LEFT))
    expect(app.selected==0,"Left moves the selection back")
    app._unhandled_key_input(_key(KEY_LEFT))
    expect(app.selected==0,"Left stops at the first slot")
    app._unhandled_key_input(_key(KEY_RIGHT))
    expect(app.selected==1,"Right moves the selection forward")
    app._unhandled_key_input(_key(KEY_Z,true))
    expect(int(app.state["entries"][1])==2,"Ctrl+Z undoes the erase")

    app._unhandled_key_input(_key(KEY_Z))
    expect(int(app.state["entries"][1])==2,"plain Z is not an undo")
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Entry: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
