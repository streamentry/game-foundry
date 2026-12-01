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
    scene.deal()
    # Melds are scored once per deal before the first card; a card tapped early is refused.
    var early_size: int = scene.hands[0].size()
    scene.human(scene.hands[0][0])
    check(scene.hands[0].size() == early_size, "no card is played before melds are scored")
    check(scene.melds_pending, "melds pending after a deal")
    scene.score_melds()
    check(not scene.melds_pending, "scoring melds clears the pending step")
    for _trick in range(24):
        if scene.finished:
            break
        var options=R.legal(scene.hands[0],scene.lead,scene.trump,scene.stock.is_empty())
        if options.is_empty():
            check(false,"no legal card")
            break
        scene.human(options[0])
    check(scene.finished,"24 tricks finish")
    check(scene.tricks[0]+scene.tricks[1]==250,"conserve trick points")
    check(scene.read_data().get("deals",0)>=1,"save readback")
    # A fresh scene restores the finished deal and its counts from the save.
    var again=load("res://scenes/main.tscn").instantiate()
    root.add_child(again)
    await process_frame
    check(again.deals==scene.deals and again.wins==scene.wins,"progress restored on relaunch")
    check(again.finished==scene.finished and again.totals==scene.totals,"finished deal restored")
    again.queue_free()
    scene.queue_free()
    await process_frame
    print("SCENE_FAILURES: ",failures)
    quit(0 if failures==0 else 1)
