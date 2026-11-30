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
    for i in range(4):
        scene.select_slot(i)
        scene.put(p["words"].find(p["answer"][i]))
    check(R.complete(p,scene.placed),"solve through scene")
    scene.undo()
    check(not R.complete(p,scene.placed),"undo")
    scene.level(1)
    check(int(scene.read_data().get("level",-1))==1,"save readback")
    scene.queue_free()
    await process_frame
    print("SCENE_FAILURES: ",failures)
    quit(0 if failures==0 else 1)
