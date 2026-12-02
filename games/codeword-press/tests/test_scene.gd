extends SceneTree
const R=preload("res://scripts/rules.gd")
var failures=0
func check(ok: bool,what: String) -> void:
    if not ok:
        failures+=1
        push_error(what)
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    # CI isolates XDG_DATA_HOME. This test writes a local playtest save.
    var scene=load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    check(scene.page!=null and scene.page.get_child_count()>2,"scene builds controls")
    scene.level(0)
    var p=R.LEVELS[0]
    for n in range(1,27):
        if p["answer"][n]!="" and not n in p["givens"]:
            scene.choose(n)
            scene.put(p["answer"][n])
    check(R.complete(p,scene.a),"solve through scene")
    scene.undo()
    check(not R.complete(p,scene.a),"undo")
    check(scene.read_data().get("a",[]).size()==27,"save readback")

    # Auto-advance: filling an empty code moves the selection; undo reselects the changed code.
    var p1=R.LEVELS[1]
    scene.boards.erase("1")
    scene.level(1)
    check(scene.a==R.blank(p1),"level 1 starts blank")
    var n0: int=scene.selected
    check(n0>0,"blank board selects a code")
    scene.put(p1["answer"][n0])
    var expect_sel: int=R.next_open(p1,scene.a,n0)
    if expect_sel==0:
        expect_sel=n0
    check(scene.selected!=n0 or expect_sel==n0,"fill advances selection")
    check(scene.selected==expect_sel,"selection moves to next open code")
    scene.undo()
    check(scene.selected==n0,"undo reselects the changed code")
    check(scene.a==R.blank(p1),"undo restores blank board")

    # Hint: free, repeatable, fills until the press is printed.
    var hints := 0
    while not R.complete(p1,scene.a) and hints<30:
        scene.hint()
        hints+=1
    check(R.complete(p1,scene.a),"hints complete level 1 within 30 presses")
    check(scene.hint_btn.disabled,"hint disabled once printed")
    check(scene.history.size()>0,"hint presses are undoable")

    # Today's press: a calm daily shortcut in the menu, no streaks or counters.
    check(scene.today_index()==R.daily_index(int(Time.get_unix_time_from_system()/86400)),"today index uses the daily helper")
    scene._open_menu()
    await process_frame
    var today_btn=scene.find_child("TodayButton",true,false)
    check(today_btn!=null and today_btn.text.contains("Press"),"menu shows today's press button")
    scene._close_sheets()

    # Hardware keyboard: letters fill the selected code, Ctrl+Z undoes, arrows move.
    scene.boards.erase("3")
    scene.level(3)
    var p3=R.LEVELS[3]
    var kn: int=R.next_open(p3,scene.a,0)
    check(kn>0,"level 3 has an open code")
    scene.choose(kn)
    var letter: String=p3["answer"][kn]
    var letter_key: int=KEY_A+"ABCDEFGHIJKLMNOPQRSTUVWXYZ".find(letter)
    var ev=InputEventKey.new()
    ev.keycode=letter_key
    ev.physical_keycode=letter_key
    ev.pressed=true
    scene._unhandled_key_input(ev)
    check(scene.a[kn]==letter,"letter key fills the selected code")
    var ev_undo=InputEventKey.new()
    ev_undo.keycode=KEY_Z
    ev_undo.pressed=true
    ev_undo.ctrl_pressed=true
    scene._unhandled_key_input(ev_undo)
    check(scene.a[kn]=="","ctrl+z undoes the keyed letter")
    scene.choose(kn)
    var before_sel: int=scene.selected
    var ev_right=InputEventKey.new()
    ev_right.keycode=KEY_RIGHT
    ev_right.pressed=true
    scene._unhandled_key_input(ev_right)
    check(scene.selected==R.step_code(p3,before_sel,1),"right arrow moves to the next code")
    scene.choose(kn)
    var ev_echo=InputEventKey.new()
    ev_echo.keycode=letter_key
    ev_echo.pressed=true
    ev_echo.echo=true
    var board_before: Array=scene.a.duplicate()
    scene._unhandled_key_input(ev_echo)
    check(scene.a==board_before,"echo key events do not change the board")
    scene.choose(kn)
    scene._open_menu()
    await process_frame
    var ev_menu=InputEventKey.new()
    ev_menu.keycode=letter_key
    ev_menu.pressed=true
    board_before=scene.a.duplicate()
    scene._unhandled_key_input(ev_menu)
    check(scene.a==board_before,"keys do nothing while a sheet is open")
    scene._close_sheets()

    # Hint replaces a wrong letter on a non-given code with the correct one.
    scene.level(2)
    var p2=R.LEVELS[2]
    var wrong_code := 0
    for n in R.used_codes(p2):
        if not n in p2["givens"]:
            wrong_code=n
            break
    var bad := ""
    for ch in R.LETTERS:
        if not ch in p2["answer"]:
            bad=ch
            break
    check(wrong_code>0 and bad!="","level 2 has a free code and an unused letter")
    scene.choose(wrong_code)
    scene.put(bad)
    check(scene.a[wrong_code]==bad,"wrong letter placed for hint test")
    scene.hint()
    check(scene.a[wrong_code]==p2["answer"][wrong_code],"hint replaces wrong letter with the answer")
    check(scene.note.begins_with("Hint:"),"hint note names the hinted code")

    DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
    scene.queue_free()
    await process_frame
    print("SCENE_FAILURES: ",failures)
    quit(0 if failures==0 else 1)
