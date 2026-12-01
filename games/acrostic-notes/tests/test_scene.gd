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
    scene.queue_free()
    await process_frame
    print("SCENE_FAILURES: ",failures)
    quit(0 if failures==0 else 1)
