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
    scene.level(0)
    check(scene.placed.count(-1)==1,"switching puzzles resumes partial board")
    scene.level(24)
    scene.restart_puzzle()
    var full=R.EDITIONS[0]
    for i in range(6):
        scene.select_slot(i)
        scene.put(full["words"].find(full["answer"][i]))
    check(R.complete(full,scene.placed),"expanded lattice solve")
    check(24 in scene.solved,"completion tracked")
    var rel: Array = scene.released_daily()
    check(rel.size()>=1 and rel[0]==scene.today_index(),"archive starts with today's paper")
    for i in rel:
        check(i>=scene.DAILY_START and i<R.catalog().size(),"released papers are daily editions")
    check(rel.size()==mini(scene.days_released(),R.DAILY.size()-1)+1,"no future papers in the archive")
    scene.level(0)
    scene.next()
    check(scene.index==scene.today_index() or scene.index in rel,"next prefers today's paper and back issues")
    scene.queue_free()
    await process_frame
    print("SCENE_FAILURES: ",failures)
    quit(0 if failures==0 else 1)
