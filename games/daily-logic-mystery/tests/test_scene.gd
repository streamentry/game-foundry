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
    var p=R.CASES[0]
    for g in range(2):
        for i in range(3):
            scene.choose(g,i,p["answer"][g][i])
    check(R.complete(p,scene.a),"solve through scene")
    scene.undo()
    check(not R.complete(p,scene.a),"undo")
    check(scene.read_data().get("a",[]).size()==2,"save readback")
    scene.level(12)
    scene.restart_case()
    var full=R.FILES[0]
    scene.toggle_exclusion(0,0,1)
    check(scene.excluded.size()==1 and scene.a==R.blank(4),"pencil marks do not assign")
    scene.toggle_mark(0)
    scene.level(1)
    scene.level(12)
    check(scene.excluded.size()==1 and scene.marked==[0],"case notes resume")
    for g in range(2):
        for i in range(4):
            scene.choose(g,i,full["answer"][g][i])
    check(R.complete(full,scene.a) and 12 in scene.completed,"expanded case completed")
    scene.queue_free()
    await process_frame
    print("SCENE_FAILURES: ",failures)
    quit(0 if failures==0 else 1)
