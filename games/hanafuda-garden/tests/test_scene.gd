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
    scene.restart()
    for _round in range(6):
        for _step in range(40):
            if scene.phase=="round_end" or scene.phase=="finished":
                break
            if scene.phase=="decision":
                scene.stop_now()
            elif scene.phase=="match":
                var options=R.matches(scene.pending,scene.table)
                check(options.size()==2,"legal match choice")
                scene.choose_match(options[0])
            elif scene.phase=="play" and not scene.hands[0].is_empty():
                scene.human_card(scene.hands[0][0])
            else:
                check(false,"stalled hand")
                break
        check(scene.phase=="round_end","round completes")
        scene.deal()
    check(scene.phase=="finished" and scene.round_index==6,"six rounds complete")
    check(scene.read_data().get("round",0)==6,"save readback")
    scene.queue_free()
    await process_frame
    print("SCENE_FAILURES: ",failures)
    quit(0 if failures==0 else 1)
