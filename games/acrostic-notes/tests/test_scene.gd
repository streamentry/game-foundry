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
    var p=R.PUZZLES[0]
    for i in range(p["items"].size()):
        scene.pick(i)
        for c in p["items"][i]["answer"]:
            scene.type_letter(c)
    check(R.complete(p,scene.a),"solve through scene")
    scene.undo()
    check(not R.complete(p,scene.a),"undo")
    check(scene.read_data().get("a",[]).size()==p["items"].size(),"save readback")
    # Clue bar: ‹ › skip completed clues while an open one remains.
    var last: int = p["items"].size() - 1
    scene.pick(0)
    scene.step_clue(1)
    check(scene.selected==last,"next clue skips completed clues")
    scene.step_clue(1)
    check(scene.selected==0,"next clue wraps when no other clue is open")
    check(scene.dock.slot_letters.size()==p["items"][0]["answer"].length(),"clue bar shows the selected clue's slots")
    # Hint: one letter at a time, undoable; a finished clue hands selection to the next open one.
    scene.level(1)
    var p1=R.PUZZLES[1]
    scene.pick(0)
    scene.hint_letter()
    check(scene.a[0]==p1["items"][0]["answer"].substr(0,1),"hint reveals the first letter")
    scene.undo()
    check(scene.a[0]=="","undo removes the hint")
    for c in p1["items"][0]["answer"]:
        scene.type_letter(c)
    check(scene.selected!=0,"completed clue moves selection to the next open clue")
    for i in range(p1["items"].size()):
        scene.pick(i)
        for k in p1["items"][i]["answer"].length():
            scene.hint_letter()
    check(R.complete(p1,scene.a),"hints alone finish the note")
    # Hardware keyboard on note 0 (blank answers).
    scene.level(0)
    await process_frame
    await process_frame
    scene.pick(0)
    var key := InputEventKey.new()
    key.pressed = true
    key.keycode = KEY_RIGHT
    scene._unhandled_key_input(key)
    check(scene.selected==1,"right arrow moves to the next clue")
    scene.pick(0)
    var first: String = p["items"][0]["answer"].substr(0,1)
    var letter := InputEventKey.new()
    letter.pressed = true
    letter.keycode = KEY_A + (first.unicode_at(0) - 65)
    scene._unhandled_key_input(letter)
    check(scene.a[0]==first,"a letter key types into the selected clue")
    var back := InputEventKey.new()
    back.pressed = true
    back.keycode = KEY_BACKSPACE
    scene._unhandled_key_input(back)
    check(scene.a[0]=="","backspace removes the typed letter")
    # Whole-word tap: a tap at a linked letter's centre selects that letter's clue.
    var target := -1
    var target_row: HBoxContainer = null
    for row in scene.passage_flow.get_children():
        for pos in row.get_meta("positions", []):
            if target < 0 and not (scene.link[pos] as Array).is_empty():
                target = pos
                target_row = row
    check(target >= 0 and target_row != null,"a word row holds a linked letter")
    if target >= 0 and target_row != null:
        var slot: Control = scene.slot_nodes[target]
        scene.pick(p["items"].size() - 1)
        scene._word_tap(target_row, slot.position.x + slot.size.x / 2.0)
        check(scene.selected==scene.link[target][0],"word tap selects the clue of the nearest linked letter")
    # Keys are ignored while a sheet is open.
    scene._open_menu()
    var before: Array = scene.a.duplicate()
    var b := InputEventKey.new()
    b.pressed = true
    b.keycode = KEY_B
    scene._unhandled_key_input(b)
    check(scene.a==before,"keys are ignored while a sheet is open")
    scene._close_sheets()
    # Notebook lists all 12 notes; an open unsolved note offers "Back to this note", which keeps it open.
    scene.level(2)
    scene.solved.erase(2)
    scene._open_notebook()
    await process_frame
    for i in R.PUZZLES.size():
        check(scene.sheet_layer.find_child("NoteEntry%d" % i,true,false)!=null,"notebook lists note %d" % (i+1))
    var entry2: Node = scene.sheet_layer.find_child("NoteEntry2",true,false)
    var pills: Array = entry2.find_children("*","Button",true,false) if entry2!=null else []
    check(not pills.is_empty() and (pills[0] as Button).text=="Back to this note","open unsolved note offers Back to this note")
    scene._close_sheets()
    check(scene.index==2,"closing the notebook keeps the open note")
    scene._close_sheets()
    scene.queue_free()
    await process_frame
    print("SCENE_FAILURES: ",failures)
    quit(0 if failures==0 else 1)
